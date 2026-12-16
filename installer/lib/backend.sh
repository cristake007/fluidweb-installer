#!/usr/bin/env bash
# Development backend provisioning; no application schema or business data.
backend_compose() (
  local name="$1" directory="$2" root="$3"
  shift 3
  unset COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES COMPOSE_ENV_FILES POSTGRES_IMAGE
  unset FLUIDWEB_BACKEND_SOURCE FLUIDWEB_BACKEND_BUILD FLUIDWEB_BACKEND_UID FLUIDWEB_BACKEND_GID
  docker_install_command "$DOCKER_ACCESS" compose --project-name "$name" \
    --project-directory "$directory" --env-file "$directory/.env" --env-file "$directory/backend.env" \
    -f "$directory/compose.yaml" -f "$directory/compose.backend.yaml" "$@"
)

backend_install() (
  set +x
  umask 077
  local name="$1" directory="$2" root="$3" item path command
  local log="$directory/backend.log"
  root="$(realpath -e -- "$root")" || return 1
  [[ -f "$directory/database.ready" && ! -L "$directory/database.ready" ]] || return 1
  [[ "$(cat "$directory/database.ready")" == DATABASE_STATE=ready ]] || return 1
  [[ -f "$root/backend/composer.json" && -f "$root/docker/backend/Dockerfile" ]] || return 1
  [[ -w "$root/backend" ]] || { printf '%s\n' 'Backend workspace is not writable.' >&2; return 1; }
  if [[ "$(id -u)" == 0 ]]; then
    printf '%s\n' 'Run Development installation as the source owner, not root; the installer handles Docker sudo when needed.' >&2
    return 1
  fi
  for item in backend-vendor backend-var run; do
    path="$directory/$item"
    if [[ -e "$path" || -L "$path" ]]; then
      [[ -d "$path" && ! -L "$path" && -O "$path" ]] || return 1
    else
      mkdir -m 700 -- "$path" || return 1
    fi
  done
  for item in vendor var; do
    path="$root/backend/$item"
    if [[ -e "$path" || -L "$path" ]]; then
      [[ -d "$path" && ! -L "$path" && -O "$path" ]] || return 1
    else
      mkdir -- "$path" || return 1
    fi
  done
  for item in compose.backend.yaml backend.env backend.log backend.ready; do
    path="$directory/$item"
    [[ ! -e "$path" && ! -L "$path" ]] || {
      printf '%s\n' 'Backend runtime files already exist; use Clean reinstall for a development reset.' >&2; return 1;
    }
  done
  # Explicit env files work with direct Docker access and sudo.
  if [[ "$root" == *"'"* || "$root" == *\\* || "$root" == *$'\n'* || "$root" == *$'\r'* ]]; then
    printf '%s\n' 'Backend source path contains unsupported dotenv quoting characters.' >&2; return 1
  fi
  (set -C; cat "$root/installer/templates/compose/backend.yaml" > "$directory/compose.backend.yaml" &&
    printf "FLUIDWEB_BACKEND_SOURCE='%s/backend'\nFLUIDWEB_BACKEND_BUILD='%s/docker/backend'\nFLUIDWEB_BACKEND_UID=%s\nFLUIDWEB_BACKEND_GID=%s\n" \
      "$root" "$root" "$(id -u)" "$(id -g)" > "$directory/backend.env" &&
    : > "$log") || return 1
  if ! backend_compose "$name" "$directory" "$root" config --quiet >> "$log" 2>&1 ||
     ! backend_compose "$name" "$directory" "$root" build backend >> "$log" 2>&1; then
    printf 'Backend image build failed. See %s.\n' "$log" >&2; return 1
  fi
  # The initial fresh development workspace has no lockfile yet. Flex writes
  # the native skeleton files and lockfiles to the source repository.
  command=install
  [[ -f "$root/backend/composer.lock" ]] || command=update
  printf 'Composer %s (Development only).\n' "$command" >> "$log"
  if ! backend_compose "$name" "$directory" "$root" run --rm --no-deps -T backend \
      composer "$command" --no-interaction --prefer-dist >> "$log" 2>&1; then
    printf 'Symfony dependencies could not be installed. See %s.\n' "$log" >&2; return 1
  fi
  if [[ ! -f "$root/backend/composer.lock" || ! -f "$root/backend/bin/console" ||
        ! -f "$root/backend/public/index.php" || ! -f "$root/backend/src/Kernel.php" ]]; then
    printf 'Symfony workspace or lockfile is incomplete. See %s.\n' "$log" >&2; return 1
  fi
  if ! backend_compose "$name" "$directory" "$root" up -d --no-deps --wait --wait-timeout 120 backend >> "$log" 2>&1 ||
     ! backend_compose "$name" "$directory" "$root" exec -T backend php bin/console about --no-interaction >> "$log" 2>&1; then
    printf 'PHP-FPM or Symfony startup check failed. See %s.\n' "$log" >&2; return 1
  fi
  # DBAL checks the real application login on the Compose network. Neither
  # credentials nor database exception details are passed to the host log.
  if ! backend_compose "$name" "$directory" "$root" exec -T backend php -r '
    require "/app/vendor/autoload.php";
    try {
      $password = trim(file_get_contents("/run/secrets/database-password"));
      $connection = \Doctrine\DBAL\DriverManager::getConnection([
        "driver" => "pdo_pgsql", "host" => "db", "port" => 5432,
        "dbname" => "fluidweb", "user" => "fluidweb", "password" => $password
      ]);
      if ($connection->fetchOne("SELECT current_user") !== "fluidweb") exit(1);
      echo "DBAL authenticated connection verified.\n";
    } catch (\Throwable $e) { exit(1); }
  ' >> "$log" 2>/dev/null; then
    printf 'Backend database connection failed. See %s.\n' "$log" >&2; return 1
  fi
  (set -C; printf '%s\n' 'BACKEND_STATE=ready' > "$directory/backend.ready") || return 1
  printf '%s\n' 'PHP-FPM socket, Symfony console and DBAL verified. HTTP verification remains for Nginx.' >> "$log"
)

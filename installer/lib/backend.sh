#!/usr/bin/env bash
# Development Java/Open Liberty provisioning. No application schema or business data.
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/progress.sh"
backend_compose() (
  local name="$1" directory="$2" root="$3"
  shift 3
  unset COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES COMPOSE_ENV_FILES POSTGRES_IMAGE
  unset FLUIDWEB_BACKEND_SOURCE FLUIDWEB_BACKEND_BUILD FLUIDWEB_BACKEND_UID FLUIDWEB_BACKEND_GID FLUIDWEB_BACKEND_PORT
  docker_install_command "$DOCKER_ACCESS" compose --project-name "$name" \
    --project-directory "$directory" --env-file "$directory/.env" --env-file "$directory/backend.env" \
    -f "$directory/compose.yaml" -f "$directory/compose.backend.yaml" "$@"
)

# Root operates the installer directly, not the Java process. A standard
# operator retains their own numeric identity inside the Development container.
backend_runtime_identity() {
  local uid gid
  uid="$(id -u)" || return 1
  gid="$(id -g)" || return 1
  [[ "$uid" =~ ^[0-9]+$ && "$gid" =~ ^[0-9]+$ ]] || return 1
  if [[ "$uid" == 0 ]]; then uid=10001; gid=10001; fi
  printf '%s:%s\n' "$uid" "$gid"
}

backend_upstream_port() {
  local frontend="$1" candidate rc
  for ((candidate=9080; candidate<9180; candidate++)); do
    [[ "$candidate" != "$frontend" ]] || continue
    rc=0
    requirements_port "$candidate" || rc=$?
    case "$rc" in
      0) printf '%s\n' "$candidate"; return 0 ;;
      1) ;;
      *) return 1 ;;
    esac
  done
  return 1
}

backend_install() (
  set +x
  umask 077
  local name="$1" directory="$2" root="$3" item path identity uid gid port frontend owner
  local progress_callback="${4:-}" progress_total=4 log="$directory/backend.log"
  local installer_root
  installer_root="$(realpath -e -- "$root")" || return 1
  root="$(application_source "$directory")" || return 1
  [[ -f "$directory/database.ready" && ! -L "$directory/database.ready" ]] || return 1
  [[ "$(cat "$directory/database.ready")" == DATABASE_STATE=ready ]] || return 1
  [[ -f "$root/backend/pom.xml" && -f "$root/docker/backend/Dockerfile" ]] || return 1
  [[ -d "$root/backend" && ! -L "$root/backend" && -O "$root/backend" && -w "$root/backend" ]] || {
    printf '%s\n' 'Backend workspace must be owned and writable by the current operator.' >&2; return 1
  }
  identity="$(backend_runtime_identity)" || return 1
  uid="${identity%:*}"; gid="${identity#*:}"
  frontend="$(instance_conf_value "$directory/instance.conf" FRONTEND_PORT)" || return 1
  [[ "$frontend" =~ ^[1-9][0-9]{0,4}$ ]] || return 1
  port="$(backend_upstream_port "$frontend")" || {
    printf '%s\n' 'No free backend HTTP loopback port found (9080–9179).' >&2; return 1
  }
  for item in compose.backend.yaml backend.env backend.log backend.ready; do
    path="$directory/$item"
    [[ ! -e "$path" && ! -L "$path" ]] || {
      printf '%s\n' 'Backend runtime files already exist; use Clean reinstall for a development reset.' >&2; return 1;
    }
  done
  if [[ "$root" == *"'"* || "$root" == *\\* || "$root" == *$'\n'* || "$root" == *$'\r'* ]]; then
    printf '%s\n' 'Backend source path contains unsupported dotenv quoting characters.' >&2; return 1
  fi
  # The private parent stays owned by the operator. Only its two dedicated
  # mount roots may be reassigned to the non-root container identity.
  path="$directory/backend-work"
  if [[ -e "$path" || -L "$path" ]]; then
    [[ -d "$path" && ! -L "$path" && -O "$path" && "$(stat -c %a -- "$path")" == 700 ]] || return 1
  else
    mkdir -m 700 -- "$path" || return 1
  fi
  for item in cache target; do
    path="$directory/backend-work/$item"
    if [[ -e "$path" || -L "$path" ]]; then
      [[ -d "$path" && ! -L "$path" ]] || return 1
      owner="$(stat -c %u -- "$path")" || return 1
      [[ "$owner" == "$EUID" || ( "$EUID" == 0 && "$owner" == "$uid" ) ]] || return 1
    else
      mkdir -m 700 -- "$path" || return 1
    fi
  done
  # Empty mount point in the source tree. No ownership changes to sources.
  path="$root/backend/target"
  if [[ -e "$path" || -L "$path" ]]; then
    [[ -d "$path" && ! -L "$path" && -O "$path" ]] || return 1
  else
    mkdir -m 755 -- "$path" || return 1
  fi
  (set -C; cat "$installer_root/installer/templates/compose/backend.yaml" > "$directory/compose.backend.yaml" &&
    printf "FLUIDWEB_BACKEND_SOURCE='%s/backend'\nFLUIDWEB_BACKEND_BUILD='%s/docker/backend'\nFLUIDWEB_BACKEND_UID=%s\nFLUIDWEB_BACKEND_GID=%s\nFLUIDWEB_BACKEND_PORT=%s\n" \
      "$root" "$root" "$uid" "$gid" "$port" > "$directory/backend.env" &&
    : > "$log") || return 1
  if ! backend_compose "$name" "$directory" "$root" config --quiet >> "$log" 2>&1; then
    printf 'Backend Compose configuration failed. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$progress_callback" 1 "$progress_total"
  if ! backend_compose "$name" "$directory" "$root" build backend >> "$log" 2>&1; then
    printf 'Backend image build failed. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$progress_callback" 2 "$progress_total"
  if ! backend_compose "$name" "$directory" "$root" up -d --no-deps --wait --wait-timeout 600 backend >> "$log" 2>&1; then
    backend_compose "$name" "$directory" "$root" logs --no-color --tail 100 backend >> "$log" 2>&1 || true
    printf 'Open Liberty startup or readiness failed. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$progress_callback" 3 "$progress_total"
  # Real HTTP readiness verifies JDBC login. No schema initialization.
  if ! backend_compose "$name" "$directory" "$root" exec -T --user "$identity" backend \
      curl -fsS --max-time 10 http://127.0.0.1:9080/api/health/ready >> "$log" 2>&1; then
    printf 'Backend HTTP/JDBC verification failed. See %s.\n' "$log" >&2; return 1
  fi
  (set -C; printf '%s\n' 'BACKEND_STATE=ready' > "$directory/backend.ready") || return 1
  printf '\nOpen Liberty HTTP and authenticated PostgreSQL verified; host upstream 127.0.0.1:%s.\n' "$port" >> "$log"
  operation_progress "$progress_callback" 4 "$progress_total"
)

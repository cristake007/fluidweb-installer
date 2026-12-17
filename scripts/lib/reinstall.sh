#!/usr/bin/env bash
# Incremental Development clean reinstall. Never source instance metadata or adopt resources.
instance_conf_value() {
  local file="$1" key="$2" line value='' count=0
  [[ -f "$file" && ! -L "$file" && -O "$file" ]] || return 1
  while IFS= read -r line; do
    if [[ "$line" == "$key="* ]]; then
      value="${line#*=}"
      count=$((count+1))
    fi
  done < "$file"
  [[ "$count" == 1 && -n "$value" ]] || return 1
  printf '%s\n' "$value"
}

instance_discover() (
  local base="$1" dir name mode
  shopt -s nullglob
  for dir in "$base"/*; do
    [[ -d "$dir" && ! -L "$dir" && -O "$dir" ]] || continue
    name="$(instance_conf_value "$dir/instance.conf" INSTANCE_NAME)" || continue
    mode="$(instance_conf_value "$dir/instance.conf" ENVIRONMENT)" || continue
    [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ && "${dir##*/}" == "$name" ]] || continue
    [[ "$mode" == Development || "$mode" == Production ]] || continue
    printf '%s\t%s\n' "$name" "$mode"
  done
)

reinstall_check_runtime() (
  local name="$1" directory="$2" root="$3" file value ancestor hash
  local environment="${4:-Development}"
  [[ "$environment" == Development || "$environment" == Production ]] || return 1
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ && "${directory##*/}" == "$name" ]] || return 1
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" && -w "$directory" ]] || return 1
  [[ "$(realpath -e -- "$directory")" == "$directory" ]] || return 1
  [[ "$directory" != "$root" && "$directory" != "$root/"* ]] || return 1
  ancestor="$directory"
  while true; do
    [[ ! -e "$ancestor/.git" && ! -L "$ancestor/.git" ]] || return 1
    [[ "$ancestor" != / ]] || break
    ancestor="${ancestor%/*}"; ancestor="${ancestor:-/}"
  done
  file="$directory/instance.conf"
  for value in 'FORMAT_VERSION=1' 'STATE=prepared' "ENVIRONMENT=$environment" "INSTANCE_NAME=$name" "COMPOSE_PROJECT_NAME=$name" 'COMPOSE_FILE=compose.yaml' 'DATABASE_HOST=db' 'DATABASE_PORT=5432' 'DATABASE_NAME=fluidweb' 'DATABASE_USER=fluidweb' 'DATABASE_PASSWORD_FILE=secrets/database-password' 'DATABASE_ADMIN_PASSWORD_FILE=secrets/postgres-admin-password' 'APP_SECRET_FILE=secrets/app-secret'; do
    [[ "$(instance_conf_value "$file" "${value%%=*}")" == "${value#*=}" ]] || return 1
  done
  [[ -d "$directory/secrets" && ! -L "$directory/secrets" && -O "$directory/secrets" ]] || return 1
  for file in database-password postgres-admin-password app-secret; do
    file="$directory/secrets/$file"
    [[ -f "$file" && ! -L "$file" && -O "$file" && "$(stat -c %a -- "$file")" == 600 ]] || return 1
    IFS= read -r value < "$file" || return 1
    [[ "$value" =~ ^[0-9a-f]{64}$ ]] || return 1
  done
  for file in compose.yaml .env database.log database.ready; do
    file="$directory/$file"
    if [[ -e "$file" || -L "$file" ]]; then
      [[ -f "$file" && ! -L "$file" && -O "$file" ]] || return 1
    fi
  done
  for file in compose.backend.yaml backend.env backend.log backend.ready compose.frontend.yaml frontend.env frontend.log frontend.ready nginx.conf nginx.log; do
    file="$directory/$file"
    if [[ -e "$file" || -L "$file" ]]; then
      [[ -f "$file" && ! -L "$file" && -O "$file" ]] || return 1
    fi
  done
  if [[ "$environment" == Production ]]; then
    [[ ! -e "$directory/compose.backend.yaml" && ! -e "$directory/compose.frontend.yaml" ]] || return 1
    for file in compose.production.yaml production.env production.log production.ready installation.ready secrets/production-database-password; do
      file="$directory/$file"
      if [[ -e "$file" || -L "$file" ]]; then
        [[ -f "$file" && ! -L "$file" && -O "$file" ]] || return 1
      fi
    done
    if [[ -f "$directory/compose.production.yaml" ]]; then
      cmp -s "$root/scripts/templates/compose/production.yaml" "$directory/compose.production.yaml" || return 1
      # The instance keeps its own saved release image; a newer installer
      # digest must not make an existing installation unmanageable.
      if [[ -e "$directory/production.env" || -L "$directory/production.env" ]]; then
        production_saved_image "$directory" >/dev/null || return 1
      else
        # Interrupted before the image was saved: only an unfinished install.
        [[ ! -e "$directory/production.ready" && ! -L "$directory/production.ready" ]] || return 1
      fi
      [[ "$(stat -c %a -- "$directory/secrets/production-database-password")" == 644 ]] || return 1
      cmp -s "$directory/secrets/database-password" "$directory/secrets/production-database-password" || return 1
    elif [[ -e "$directory/production.env" || -e "$directory/production.ready" ]]; then
      return 1
    fi
  fi
  if [[ -f "$directory/compose.backend.yaml" ]]; then
    cmp -s "$root/scripts/templates/compose/backend.yaml" "$directory/compose.backend.yaml" ||
      cmp -s "$root/scripts/templates/compose/legacy/php-backend.yaml" "$directory/compose.backend.yaml" || return 1
  elif [[ -e "$directory/backend.log" || -e "$directory/backend.ready" ]]; then
    return 1
  fi
  if [[ -f "$directory/compose.frontend.yaml" ]]; then
    cmp -s "$root/scripts/templates/compose/frontend.yaml" "$directory/compose.frontend.yaml" || return 1
  elif [[ -e "$directory/frontend.log" || -e "$directory/frontend.ready" ]]; then
    return 1
  fi
  for file in backend-vendor backend-var run backend-work; do
    file="$directory/$file"
    if [[ -e "$file" || -L "$file" ]]; then
      [[ -d "$file" && ! -L "$file" && -O "$file" ]] || return 1
    fi
  done
  if [[ -d "$directory/backend-work" ]]; then
    [[ "$(stat -c %a -- "$directory/backend-work")" == 700 ]] || return 1
    for file in cache target; do
      file="$directory/backend-work/$file"
      if [[ -e "$file" || -L "$file" ]]; then
        [[ -d "$file" && ! -L "$file" ]] || return 1
        value="$(stat -c %u -- "$file")" || return 1
        [[ "$value" == "$EUID" || ( "$EUID" == 0 && "$value" == 10001 ) ]] || return 1
      fi
    done
  fi
  if [[ -e "$directory/run/php-fpm.sock" || -L "$directory/run/php-fpm.sock" ]]; then
    [[ -S "$directory/run/php-fpm.sock" && ! -L "$directory/run/php-fpm.sock" && -O "$directory/run/php-fpm.sock" ]] || return 1
  fi
  if [[ -f "$directory/compose.yaml" ]]; then
    hash="$(sha256sum -- "$directory/compose.yaml")" || return 1
    hash="${hash%% *}"
    # Only the original DB-only template or the current DB-only template is supported.
    if [[ "$hash" == 2469da4cffc47dcdd6fa382273bc0a6b983aa04281aa2f86b858d5c733b9a355 ]]; then
      [[ ! -e "$directory/.env" ]] || return 1
    else
      [[ "$hash" == 4afd8f0d071e5a3b0626808b8858816ac18092360b3fdc3b8060637546717a0d ]] || return 1
      cmp -s "$root/compose.yaml" "$directory/compose.yaml" || return 1
      [[ -f "$directory/.env" && "$(cat "$directory/.env")" == 'POSTGRES_IMAGE=postgres:18.7-trixie' ]] || return 1
    fi
  elif [[ -f "$directory/.env" ]]; then
    [[ "$(cat "$directory/.env")" == 'POSTGRES_IMAGE=postgres:18.7-trixie' ]] || return 1
  fi
)

# Require the exact database container, its Compose working directory, its named
# volume and default network. An orphaned volume alone cannot prove ownership.
reinstall_check_resources() {
  local name="$1" directory="$2" ids id actual volumes networks candidate db_id='' backend_id='' frontend_id='' endpoint
  local output_format="${3:-state}"
  local volume="${name}_db-data" network="${name}_default"
  if [[ "$output_format" == orphan ]]; then
    instance_slot_validate Development "$name" "$directory" || return 1
    [[ ! -L "$directory" && ! -e "$directory/instance.conf" && ! -L "$directory/instance.conf" ]] || return 1
  fi
  ids="$(docker_install_command "$DOCKER_ACCESS" ps -a --no-trunc --filter "label=com.docker.compose.project=$name" --format '{{.ID}}')" || return 1
  if [[ -z "$ids" ]]; then
    database_check_project "$name" || return 1
    printf '%s\n' absent
    return 0
  fi
  [[ "$output_format" == orphan || -f "$directory/compose.yaml" ]] || return 1
  while IFS= read -r candidate; do
    [[ "$candidate" =~ ^[0-9a-f]{64}$ ]] || return 1
    actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{index .Config.Labels "com.docker.compose.project"}}|{{index .Config.Labels "com.docker.compose.service"}}|{{index .Config.Labels "com.docker.compose.project.working_dir"}}|{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$candidate")" || return 1
    if [[ "$actual" == "$name|db|$directory|$directory/compose.yaml" && -z "$db_id" ]]; then
      db_id="$candidate"
    elif [[ "$actual" == "$name|fluidweb|$directory|$directory/compose.yaml,$directory/compose.production.yaml" && -z "$backend_id" && "$output_format" != orphan && -f "$directory/compose.production.yaml" &&
            "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" == Production ]]; then
      backend_id="$candidate"
      actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range .Mounts}}{{if eq .Type "volume"}}{{println .Name}}{{end}}{{end}}' "$candidate")" || return 1
      [[ -z "$actual" ]] || return 1
      actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range $name, $network := .NetworkSettings.Networks}}{{println $name}}{{end}}' "$candidate")" || return 1
      [[ "$actual" == "$network" ]] || return 1
    elif [[ "$actual" == "$name|backend|$directory|$directory/compose.yaml,$directory/compose.backend.yaml" && -z "$backend_id" && ( "$output_format" == orphan || ( -f "$directory/compose.backend.yaml" && "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" == Development ) ) ]]; then
      backend_id="$candidate"
      actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range .Mounts}}{{if eq .Type "volume"}}{{println .Name}}{{end}}{{end}}' "$candidate")" || return 1
      [[ -z "$actual" ]] || return 1
      actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range $name, $network := .NetworkSettings.Networks}}{{println $name}}{{end}}' "$candidate")" || return 1
      [[ "$actual" == "$network" ]] || return 1
    elif [[ "$actual" == "$name|frontend|$directory|$directory/compose.yaml,$directory/compose.frontend.yaml" && -z "$frontend_id" && ( "$output_format" == orphan || ( -f "$directory/compose.frontend.yaml" && "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" == Development ) ) ]]; then
      frontend_id="$candidate"
      actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range .Mounts}}{{if eq .Type "volume"}}{{println .Name}}{{end}}{{end}}' "$candidate")" || return 1
      [[ -z "$actual" ]] || return 1
      actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range $name, $network := .NetworkSettings.Networks}}{{println $name}}{{end}}' "$candidate")" || return 1
      [[ "$actual" == "$network" ]] || return 1
    else
      return 1
    fi
  done <<< "$ids"
  [[ -n "$db_id" ]] || return 1
  id="$db_id"
  actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range .Mounts}}{{if eq .Type "volume"}}{{println .Name}}{{end}}{{end}}' "$id")" || return 1
  [[ "$actual" == "$volume" ]] || return 1
  actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range $name, $network := .NetworkSettings.Networks}}{{println $name}}{{end}}' "$id")" || return 1
  [[ "$actual" == "$network" ]] || return 1
  volumes="$(docker_install_command "$DOCKER_ACCESS" volume ls --filter "label=com.docker.compose.project=$name" --format '{{.Name}}')" || return 1
  networks="$(docker_install_command "$DOCKER_ACCESS" network ls --filter "label=com.docker.compose.project=$name" --format '{{.Name}}')" || return 1
  [[ "$volumes" == "$volume" && "$networks" == "$network" ]] || return 1
  actual="$(docker_install_command "$DOCKER_ACCESS" volume inspect --format '{{index .Labels "com.docker.compose.project"}}|{{index .Labels "com.docker.compose.volume"}}' "$volume")" || return 1
  [[ "$actual" == "$name|db-data" ]] || return 1
  actual="$(docker_install_command "$DOCKER_ACCESS" network inspect --format '{{index .Labels "com.docker.compose.project"}}|{{index .Labels "com.docker.compose.network"}}' "$network")" || return 1
  [[ "$actual" == "$name|default" ]] || return 1
  actual="$(docker_install_command "$DOCKER_ACCESS" ps -a --no-trunc --filter "volume=$volume" --format '{{.ID}}')" || return 1
  [[ "$actual" == "$id" ]] || return 1
  actual="$(docker_install_command "$DOCKER_ACCESS" network inspect --format '{{range $id, $container := .Containers}}{{println $id}}{{end}}' "$network")" || return 1
  while IFS= read -r endpoint; do
    [[ -z "$endpoint" || "$endpoint" == "$id" || ( -n "$backend_id" && "$endpoint" == "$backend_id" ) || ( -n "$frontend_id" && "$endpoint" == "$frontend_id" ) ]] || return 1
  done <<< "$actual"
  if [[ "$output_format" == ids || "$output_format" == orphan ]]; then
    printf '%s|%s|%s\n' "$db_id" "$backend_id" "$frontend_id"
  elif [[ -n "$frontend_id" ]]; then
    printf '%s\n' present
  elif [[ -n "$backend_id" ]]; then
    printf 'present:%s\n' "$backend_id"
  else
    printf '%s\n' present
  fi
}

# Only called after explicit confirmation. Preserve the instance directory,
# configuration, secrets and sources; never use global Docker cleanup.
database_reinstall() (
  set +x
  local name="$1" directory="$2" root="$3" approval="$4" state file db backend frontend
  local progress_callback="${5:-}"
  [[ "$approval" == "$name" ]] || return 1
  [[ "$(sha256sum -- "$root/compose.yaml" | cut -d ' ' -f1)" == 4afd8f0d071e5a3b0626808b8858816ac18092360b3fdc3b8060637546717a0d ]] || {
    printf '%s\n' 'Clean reinstall does not recognize this database Compose template.' >&2; return 1
  }
  if ! reinstall_check_runtime "$name" "$directory" "$root"; then
    printf '%s\n' 'Clean reinstall refused: runtime identity or infrastructure configuration could not be verified.' >&2; return 1
  fi
  if ! state="$(reinstall_check_resources "$name" "$directory" ids)"; then
    printf '%s\n' 'Clean reinstall refused: Docker resource ownership could not be verified.' >&2; return 1
  fi
  if [[ "$state" != absent ]]; then
    IFS='|' read -r db backend frontend <<< "$state"
    # Remove only verified frontend/backend containers before database Compose down.
    for file in "$frontend" "$backend"; do
      [[ -n "$file" ]] || continue
      docker_install_command "$DOCKER_ACCESS" container rm -f "$file" || {
        printf '%s\n' 'Application container removal failed.' >&2; return 1;
      }
    done
    if ! database_compose "$name" "$directory" down --volumes; then
      printf '%s\n' 'Database removal failed. Runtime files were preserved.' >&2; return 1
    fi
  fi
  database_check_project "$name" || return 1
  # Only generated infrastructure artifacts are replaced; keep instance.conf and secrets.
  for file in database.ready database.log compose.yaml .env backend.ready backend.log backend.env compose.backend.yaml frontend.ready frontend.log frontend.env compose.frontend.yaml; do
    if [[ -e "$directory/$file" || -L "$directory/$file" ]]; then
      [[ -f "$directory/$file" && ! -L "$directory/$file" && -O "$directory/$file" ]] || return 1
      rm -- "$directory/$file" || return 1
    fi
  done
  file="$directory/run/php-fpm.sock"
  if [[ -e "$file" || -L "$file" ]]; then
    [[ -S "$file" && ! -L "$file" && -O "$file" ]] || return 1
    rm -- "$file" || return 1
  fi
  database_install "$name" "$directory" "$root" "$progress_callback"
)

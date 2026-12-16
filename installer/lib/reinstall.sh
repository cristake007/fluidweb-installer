#!/usr/bin/env bash
# Database-only development reset. Do not source instance metadata or adopt resources.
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
  for value in 'FORMAT_VERSION=1' 'STATE=prepared' 'ENVIRONMENT=Development' "INSTANCE_NAME=$name" "COMPOSE_PROJECT_NAME=$name" 'COMPOSE_FILE=compose.yaml' 'DATABASE_HOST=db' 'DATABASE_PORT=5432' 'DATABASE_NAME=fluidweb' 'DATABASE_USER=fluidweb' 'DATABASE_PASSWORD_FILE=secrets/database-password' 'DATABASE_ADMIN_PASSWORD_FILE=secrets/postgres-admin-password' 'APP_SECRET_FILE=secrets/app-secret'; do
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
  local name="$1" directory="$2" ids id actual volumes networks
  local volume="${name}_db-data" network="${name}_default"
  ids="$(docker_install_command "$DOCKER_ACCESS" ps -a --no-trunc --filter "label=com.docker.compose.project=$name" --format '{{.ID}}')" || return 1
  if [[ -z "$ids" ]]; then
    database_check_project "$name" || return 1
    printf '%s\n' absent
    return 0
  fi
  [[ "$ids" =~ ^[0-9a-f]{64}$ && -f "$directory/compose.yaml" ]] || return 1
  id="$ids"
  actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{index .Config.Labels "com.docker.compose.project"}}|{{index .Config.Labels "com.docker.compose.service"}}|{{index .Config.Labels "com.docker.compose.project.working_dir"}}|{{index .Config.Labels "com.docker.compose.project.config_files"}}' "$id")" || return 1
  [[ "$actual" == "$name|db|$directory|$directory/compose.yaml" ]] || return 1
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
  [[ -z "$actual" || "$actual" == "$id" ]] || return 1
  printf '%s\n' present
}

# Only called after explicit confirmation. Preserve the instance directory,
# configuration, secrets and sources; never use global Docker cleanup.
database_reinstall() (
  set +x
  local name="$1" directory="$2" root="$3" approval="$4" state file
  [[ "$approval" == "$name" ]] || return 1
  [[ "$(sha256sum -- "$root/compose.yaml" | cut -d ' ' -f1)" == 4afd8f0d071e5a3b0626808b8858816ac18092360b3fdc3b8060637546717a0d ]] || {
    printf '%s\n' 'Clean reinstall supports only the DB-only Compose template.' >&2; return 1
  }
  if ! reinstall_check_runtime "$name" "$directory" "$root"; then
    printf '%s\n' 'Clean reinstall refused: runtime identity or DB-only configuration could not be verified.' >&2; return 1
  fi
  if ! state="$(reinstall_check_resources "$name" "$directory")"; then
    printf '%s\n' 'Clean reinstall refused: Docker resource ownership could not be verified.' >&2; return 1
  fi
  if [[ "$state" == present ]]; then
    if ! database_compose "$name" "$directory" down --volumes; then
      printf '%s\n' 'Database removal failed. Runtime files were preserved.' >&2; return 1
    fi
  fi
  database_check_project "$name" || return 1
  # Only generated database artifacts are replaced; keep instance.conf and secrets.
  for file in database.ready database.log compose.yaml .env; do
    if [[ -e "$directory/$file" || -L "$directory/$file" ]]; then
      [[ -f "$directory/$file" && ! -L "$directory/$file" && -O "$directory/$file" ]] || return 1
      rm -- "$directory/$file" || return 1
    fi
  done
  database_install "$name" "$directory" "$root"
)

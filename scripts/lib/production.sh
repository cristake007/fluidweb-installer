#!/usr/bin/env bash
# Production never builds application sources on the host. The application's
# release workflow moves the alpha channel to each verified release. A new
# installation reads the channel once and pins the result in production.env as
# <repository>:<version>@sha256:<digest>; the instance never follows it again.
PRODUCTION_REPOSITORY='ghcr.io/cristake007/fluidweb'
PRODUCTION_CHANNEL="$PRODUCTION_REPOSITORY:alpha"

production_image_valid() {
  [[ "$1" =~ ^ghcr\.io/cristake007/fluidweb:[A-Za-z0-9_][A-Za-z0-9_.-]{0,127}@sha256:[0-9a-f]{64}$ ]]
}

# Print the pinned image of the current alpha release. Pull output goes to log.
production_release_image() {
  local log="$1" info version digests item digest=''
  docker_install_command "$DOCKER_ACCESS" pull "$PRODUCTION_CHANNEL" >> "$log" 2>&1 || return 1
  info="$(docker_install_command "$DOCKER_ACCESS" image inspect \
    --format '{{index .Config.Labels "org.opencontainers.image.version"}}|{{range .RepoDigests}}{{.}} {{end}}' \
    "$PRODUCTION_CHANNEL" 2>> "$log")" || return 1
  IFS='|' read -r version digests <<< "$info"
  [[ "$version" =~ ^v[0-9]+\.[0-9]+-alpha$ ]] || return 1
  for item in $digests; do
    if [[ "$item" == "$PRODUCTION_REPOSITORY@sha256:"* ]]; then digest="${item#*@}"; fi
  done
  production_image_valid "$PRODUCTION_REPOSITORY:$version@$digest" || return 1
  printf '%s\n' "$PRODUCTION_REPOSITORY:$version@$digest"
}

production_release_error() {
  printf 'The current FluidWeb release could not be read from %s. See %s.\n' "$PRODUCTION_CHANNEL" "$1/production.log" >&2
}

# Create production.log, or accept it only as this user's regular file.
production_log_ready() {
  local log="$1/production.log"
  if [[ -e "$log" || -L "$log" ]]; then
    [[ -f "$log" && ! -L "$log" && -O "$log" ]]
  else
    ( umask 077; : > "$log" )
  fi
}

production_port() {
  local port
  port="$(instance_conf_value "$1/instance.conf" FRONTEND_PORT)" || return 1
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && (( port >= 1024 && port <= 65535 )) || return 1
  printf '%s\n' "$port"
}

# The release image this instance was installed with. production.env must hold
# exactly a valid pinned image and the instance's own upstream port.
production_saved_image() {
  local directory="$1" file="$1/production.env" image port
  [[ -f "$file" && ! -L "$file" && -O "$file" ]] || return 1
  image="$(instance_conf_value "$file" FLUIDWEB_IMAGE)" || return 1
  production_image_valid "$image" || return 1
  port="$(production_port "$directory")" || return 1
  [[ "$(cat -- "$file")" == "$(printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=%s' "$image" "$port")" ]] || return 1
  printf '%s\n' "$image"
}

production_compose() (
  local name="$1" directory="$2"
  shift 2
  unset COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES COMPOSE_ENV_FILES POSTGRES_IMAGE FLUIDWEB_IMAGE FLUIDWEB_PRODUCTION_PORT
  docker_install_command "$DOCKER_ACCESS" compose --project-name "$name" \
    --project-directory "$directory" --env-file "$directory/.env" --env-file "$directory/production.env" \
    -f "$directory/compose.yaml" -f "$directory/compose.production.yaml" "$@"
)

production_preconditions() {
  local directory="$1"
  [[ "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" == Production ]] || return 1
  [[ "$(cat "$directory/database.ready" 2>/dev/null)" == DATABASE_STATE=ready ]] || return 1
  production_port "$directory" >/dev/null || return 1
  [[ -f "$directory/secrets/database-password" && ! -L "$directory/secrets/database-password" && -O "$directory/secrets/database-password" &&
     "$(stat -c %a -- "$directory/secrets/database-password")" == 600 &&
     -d "$directory/secrets" && ! -L "$directory/secrets" && -O "$directory/secrets" &&
     "$(stat -c %a -- "$directory/secrets")" == 700 ]]
}

# Create the missing generated runtime files and verify those that exist. Never
# rewrite an existing file, so a saved release image or secret copy is kept.
production_prepare_files() (
  umask 077
  set -C
  local directory="$1" root="$2" image="$3" port item copy="$1/secrets/production-database-password"
  port="$(production_port "$directory")" || return 1
  for item in compose.production.yaml production.env production.log secrets/production-database-password; do
    if [[ -e "$directory/$item" || -L "$directory/$item" ]]; then
      [[ -f "$directory/$item" && ! -L "$directory/$item" && -O "$directory/$item" ]] || return 1
    fi
  done
  # Compose bind-mounted secrets retain host permissions. The 0644 copy is
  # protected by the 0700 host directory and readable by Liberty's UID 1001.
  if [[ -e "$copy" ]]; then
    cmp -s -- "$directory/secrets/database-password" "$copy" || return 1
  else
    cp -- "$directory/secrets/database-password" "$copy" || return 1
  fi
  chmod 644 -- "$copy" || return 1
  if [[ -e "$directory/compose.production.yaml" ]]; then
    cmp -s -- "$root/scripts/templates/compose/production.yaml" "$directory/compose.production.yaml" || return 1
  else
    cat "$root/scripts/templates/compose/production.yaml" > "$directory/compose.production.yaml" || return 1
  fi
  if [[ -e "$directory/production.env" ]]; then
    production_saved_image "$directory" >/dev/null || return 1
  else
    production_image_valid "$image" || return 1
    printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=%s\n' "$image" "$port" > "$directory/production.env" || return 1
  fi
  [[ -e "$directory/production.log" ]] || : > "$directory/production.log"
)

production_start() (
  local name="$1" directory="$2" callback="${3:-}" log="$2/production.log" response
  if ! production_compose "$name" "$directory" config --quiet >> "$log" 2>&1; then
    printf 'Production Compose configuration failed. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$callback" 1 4
  if ! production_compose "$name" "$directory" pull fluidweb >> "$log" 2>&1; then
    printf 'Release image pull failed. Configure GHCR access for the selected Docker identity. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$callback" 2 4
  if ! production_compose "$name" "$directory" up -d --no-deps --wait --wait-timeout 180 fluidweb >> "$log" 2>&1; then
    production_compose "$name" "$directory" logs --no-color --tail 100 fluidweb >> "$log" 2>&1 || true
    printf 'Production container did not become ready. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$callback" 3 4
  response="$(production_compose "$name" "$directory" exec -T fluidweb curl -fsS --max-time 10 http://127.0.0.1:9080/api/health/ready 2>> "$log")" || return 1
  [[ "$response" == '{"status":"UP"}' ]] || return 1
  response="$(production_compose "$name" "$directory" exec -T fluidweb curl -fsS --max-time 10 http://127.0.0.1:9080/ 2>> "$log")" || return 1
  [[ "$response" == *'<app-root'* ]] || return 1
  printf '%s\n' PRODUCTION_STATE=ready > "$directory/production.ready" || return 1
  operation_progress "$callback" 4 4
)

production_install() (
  set +x
  umask 077
  local name="$1" directory="$2" root="$3" callback="${4:-}" item image
  production_preconditions "$directory" || return 1
  for item in compose.production.yaml production.env production.log production.ready secrets/production-database-password; do
    [[ ! -e "$directory/$item" && ! -L "$directory/$item" ]] || { echo 'Production runtime files already exist.' >&2; return 1; }
  done
  production_log_ready "$directory" || return 1
  image="$(production_release_image "$directory/production.log")" || { production_release_error "$directory"; return 1; }
  production_prepare_files "$directory" "$root" "$image" || return 1
  production_start "$name" "$directory" "$callback"
)

# Resume the image stage of an unfinished installation. Existing generated files
# are verified and kept; the database, volume and secrets are not touched.
production_resume() (
  set +x
  umask 077
  local name="$1" directory="$2" root="$3" callback="${4:-}"
  production_preconditions "$directory" || return 1
  [[ ! -e "$directory/production.ready" && ! -L "$directory/production.ready" ]] || return 1
  local saved='' replaced='' image
  if ! production_log_ready "$directory"; then
    echo 'Existing Production runtime files could not be verified. Nothing was changed.' >&2; return 1
  fi
  image="$(production_release_image "$directory/production.log")" || { production_release_error "$directory"; return 1; }
  # The application of this installation was never ready, so it may move to
  # the current release, e.g. when the saved release was broken. Instances
  # that were ready once keep their saved image.
  if saved="$(production_saved_image "$directory" 2>/dev/null)" && [[ "$saved" != "$image" ]]; then
    if ! production_replace_image "$directory" "$image"; then
      echo 'The saved release image could not be replaced. Nothing was changed.' >&2; return 1
    fi
    replaced="$saved"
  fi
  if ! production_prepare_files "$directory" "$root" "$image"; then
    echo 'Existing Production runtime files could not be verified. Nothing was changed.' >&2; return 1
  fi
  if [[ -n "$replaced" ]]; then
    printf 'Release image replaced: %s -> %s\n' "$replaced" "$image" >> "$directory/production.log" || return 1
  fi
  printf '%s\n' "Resuming release image stage: $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$directory/production.log" || return 1
  production_start "$name" "$directory" "$callback"
)

# Atomic: the file is either the old or the new complete content.
production_replace_image() (
  umask 077
  local directory="$1" image="$2" port tmp
  production_image_valid "$image" || return 1
  port="$(production_port "$directory")" || return 1
  tmp="$(mktemp -- "$directory/.production.env.XXXXXXXX")" || return 1
  if printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=%s\n' "$image" "$port" > "$tmp" &&
     mv -f -- "$tmp" "$directory/production.env"; then
    return 0
  fi
  rm -f -- "$tmp"
  return 1
)

# Final HTTP checks through host Nginx. Completion is marked separately, only
# after the administrator account exists.
production_finalize() {
  platform_production_health_check "$@"
}

production_complete() (
  umask 077
  printf '%s\n' INSTALLATION_STATE=complete > "$1/installation.ready"
)

production_installation_complete() {
  local file="$1/installation.ready"
  [[ -f "$file" && ! -L "$file" && -O "$file" && "$(cat -- "$file")" == INSTALLATION_STATE=complete ]]
}

production_vhost_installed() {
  local name="$1" directory="$2"
  [[ -f "$directory/nginx.conf" && ! -L "$directory/nginx.conf" && -O "$directory/nginx.conf" ]] || return 1
  cmp -s -- "/etc/nginx/conf.d/fluidweb-$name.conf" "$directory/nginx.conf" 2>/dev/null
}

production_marker() {
  local file="$1" expected="$2"
  [[ -e "$file" || -L "$file" ]] || return 1
  [[ -f "$file" && ! -L "$file" && -O "$file" && "$(cat -- "$file")" == "$expected" ]] || return 2
}

# Print the first unfinished stage: database, image, nginx or final. The
# final stage repeats the read-only HTTP checks, then creates the administrator.
# Refuse a completed installation and any state that is not a clean prefix.
production_resume_stage() {
  local name="$1" directory="$2" root="$3" ids db backend frontend rc item
  if production_installation_complete "$directory"; then
    echo 'This installation is already complete. Resume is not available.' >&2; return 1
  fi
  if ! reinstall_check_runtime "$name" "$directory" "$root" Production; then
    echo 'Instance configuration could not be verified. Nothing was changed.' >&2; return 1
  fi
  if [[ -e "$directory/installation.ready" || -L "$directory/installation.ready" ]]; then
    echo 'Unexpected completion marker. Nothing was changed.' >&2; return 1
  fi
  if ! ids="$(reinstall_check_resources "$name" "$directory" ids)"; then
    echo 'Docker resources of this instance could not be verified. Nothing was changed.' >&2; return 1
  fi
  db=''; backend=''
  [[ "$ids" == absent ]] || IFS='|' read -r db backend frontend <<< "$ids"
  rc=0; production_marker "$directory/database.ready" DATABASE_STATE=ready || rc=$?
  if (( rc == 2 )); then echo 'Database marker is invalid. Nothing was changed.' >&2; return 1; fi
  if (( rc == 1 )); then
    for item in compose.production.yaml production.env production.ready secrets/production-database-password nginx.conf; do
      if [[ -e "$directory/$item" || -L "$directory/$item" ]]; then
        echo 'Application files exist although the database stage is unfinished. Nothing was changed.' >&2; return 1
      fi
    done
    [[ -z "$backend" ]] || { echo 'Application container exists although the database stage is unfinished. Nothing was changed.' >&2; return 1; }
    printf '%s\n' database; return 0
  fi
  [[ -n "$db" ]] || { echo 'Database is marked ready but its container is missing. Nothing was changed.' >&2; return 1; }
  rc=0; production_marker "$directory/production.ready" PRODUCTION_STATE=ready || rc=$?
  if (( rc == 2 )); then echo 'Application marker is invalid. Nothing was changed.' >&2; return 1; fi
  if (( rc == 1 )); then
    if [[ -e "$directory/nginx.conf" || -L "$directory/nginx.conf" ]]; then
      echo 'Nginx configuration exists although the image stage is unfinished. Nothing was changed.' >&2; return 1
    fi
    printf '%s\n' image; return 0
  fi
  [[ -n "$backend" ]] || { echo 'Application is marked ready but its container is missing. Nothing was changed.' >&2; return 1; }
  if ! production_vhost_installed "$name" "$directory"; then printf '%s\n' nginx; return 0; fi
  printf '%s\n' final
}

# Start the verified existing containers needed by a resumed stage. Only starts
# stopped containers; never recreates them or touches volumes.
production_resume_services() (
  local name="$1" directory="$2" root="$3" callback="${4:-}" with_application="${5:-}" ids db backend frontend
  ids="$(reinstall_check_resources "$name" "$directory" ids)" || return 1
  [[ "$ids" != absent ]] || return 1
  IFS='|' read -r db backend frontend <<< "$ids"
  lifecycle_start_service "$db" Database 180 || return 1
  if [[ "$with_application" == application ]]; then
    [[ -n "$backend" ]] || return 1
    lifecycle_start_service "$backend" Application 600 || return 1
  fi
)

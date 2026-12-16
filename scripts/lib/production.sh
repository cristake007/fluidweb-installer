#!/usr/bin/env bash
# Pinned alpha release; Production never builds application sources on the host.
PRODUCTION_IMAGE='ghcr.io/cristake007/fluidweb:v1.0-alpha@sha256:201f2e4ae185f5b8d774d67c5215485ba0310f789c982ca17a86226a4d732f73'

production_compose() (
  local name="$1" directory="$2"
  shift 2
  unset COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES COMPOSE_ENV_FILES POSTGRES_IMAGE FLUIDWEB_IMAGE FLUIDWEB_PRODUCTION_PORT
  docker_install_command "$DOCKER_ACCESS" compose --project-name "$name" \
    --project-directory "$directory" --env-file "$directory/.env" --env-file "$directory/production.env" \
    -f "$directory/compose.yaml" -f "$directory/compose.production.yaml" "$@"
)

production_install() (
  set +x
  umask 077
  local name="$1" directory="$2" root="$3" callback="${4:-}" port item log="$directory/production.log" response
  [[ "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" == Production ]] || return 1
  [[ "$(cat "$directory/database.ready" 2>/dev/null)" == DATABASE_STATE=ready ]] || return 1
  port="$(instance_conf_value "$directory/instance.conf" FRONTEND_PORT)" || return 1
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && (( port >= 1024 && port <= 65535 )) || return 1
  for item in compose.production.yaml production.env production.log production.ready secrets/production-database-password; do
    [[ ! -e "$directory/$item" && ! -L "$directory/$item" ]] || { echo 'Production runtime files already exist.' >&2; return 1; }
  done
  [[ -f "$directory/secrets/database-password" && ! -L "$directory/secrets/database-password" && -O "$directory/secrets/database-password" &&
     "$(stat -c %a -- "$directory/secrets/database-password")" == 600 &&
     -d "$directory/secrets" && ! -L "$directory/secrets" && -O "$directory/secrets" &&
     "$(stat -c %a -- "$directory/secrets")" == 700 ]] || return 1
  # Compose bind-mounted secrets retain host permissions. The 0644 copy is
  # protected by the 0700 host directory and readable by Liberty's UID 1001.
  (set -C; cp -- "$directory/secrets/database-password" "$directory/secrets/production-database-password" &&
    chmod 644 -- "$directory/secrets/production-database-password" &&
    cat "$root/scripts/templates/compose/production.yaml" > "$directory/compose.production.yaml" &&
    printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=%s\n' "$PRODUCTION_IMAGE" "$port" > "$directory/production.env" &&
    : > "$log") || return 1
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

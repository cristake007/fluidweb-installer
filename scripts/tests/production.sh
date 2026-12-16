#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/lib/docker.sh"
source "$ROOT/scripts/lib/instance_config.sh"
source "$ROOT/scripts/lib/progress.sh"
source "$ROOT/scripts/lib/production.sh"
source "$ROOT/scripts/lib/reinstall.sh"
requirements_port() { return 0; }
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
name=fluidweb-prod
directory="$fixture/$name"
instance_prepare Production "$name" "$directory" app.example.com 8124 "$ROOT"
cp -- "$ROOT/compose.yaml" "$directory/compose.yaml"
printf '%s\n' 'POSTGRES_IMAGE=postgres:18.7-trixie' > "$directory/.env"
printf '%s\n' DATABASE_STATE=ready > "$directory/database.ready"
production_compose() {
  case "$3 $4" in
    'config --quiet'|'pull fluidweb'|'up -d') return 0 ;;
    'exec -T')
      case "$*" in
        *'/api/health/ready') printf '%s' '{"status":"UP"}' ;;
        *'http://127.0.0.1:9080/') printf '%s' '<app-root></app-root>' ;;
        *) return 1 ;;
      esac ;;
    *) return 1 ;;
  esac
}
production_install "$name" "$directory" "$ROOT"
[[ "$(cat "$directory/production.ready")" == PRODUCTION_STATE=ready ]]
[[ "$(stat -c %a "$directory/secrets/production-database-password")" == 644 ]]
reinstall_check_runtime "$name" "$directory" "$ROOT" Production
cmp -s "$directory/secrets/database-password" "$directory/secrets/production-database-password"
docker compose --project-name "$name" --project-directory "$directory" \
  --env-file "$directory/.env" --env-file "$directory/production.env" \
  -f "$directory/compose.yaml" -f "$directory/compose.production.yaml" config --quiet
config="$(docker compose --project-name "$name" --project-directory "$directory" \
  --env-file "$directory/.env" --env-file "$directory/production.env" \
  -f "$directory/compose.yaml" -f "$directory/compose.production.yaml" config)"
[[ "$config" == *'ghcr.io/cristake007/fluidweb:v1.0-alpha@sha256:201f2e4ae185f5b8d774d67c5215485ba0310f789c982ca17a86226a4d732f73'* ]]
[[ "$config" == *'host_ip: 127.0.0.1'* && "$config" == *'target: 9080'* ]]
printf '%s\n' 'FLUIDWEB_PRODUCTION_PORT=8125' > "$directory/production.env"
if reinstall_check_runtime "$name" "$directory" "$ROOT" Production; then exit 1; fi
printf '%s\n' "FLUIDWEB_IMAGE=$PRODUCTION_IMAGE" 'FLUIDWEB_PRODUCTION_PORT=8124' > "$directory/production.env"
printf '%s\n' changed > "$directory/secrets/production-database-password"
if reinstall_check_runtime "$name" "$directory" "$ROOT" Production; then exit 1; fi
printf '%s\n' 'Production image tests passed.'

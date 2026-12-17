#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/lib/docker.sh"
source "$ROOT/scripts/lib/instance_config.sh"
source "$ROOT/scripts/lib/progress.sh"
source "$ROOT/scripts/lib/production.sh"
source "$ROOT/scripts/lib/nginx.sh"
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
# The registry is simulated: the alpha channel carries a version label and
# digests of several repositories; only this repository's digest is pinned.
RELEASE_IMAGE='ghcr.io/cristake007/fluidweb:v1.1-alpha@sha256:2222222222222222222222222222222222222222222222222222222222222222'
CHANNEL_INFO='v1.1-alpha|ghcr.io/other/fluidweb@sha256:3333333333333333333333333333333333333333333333333333333333333333 ghcr.io/cristake007/fluidweb@sha256:2222222222222222222222222222222222222222222222222222222222222222 '
docker_install_command() {
  case "$2 $3" in
    'pull ghcr.io/cristake007/fluidweb:alpha') [[ "${PULL:-ok}" == ok ]] ;;
    'image inspect') [[ "$*" == *' ghcr.io/cristake007/fluidweb:alpha' ]] && printf '%s\n' "$CHANNEL_INFO" ;;
    *) return 1 ;;
  esac
}
: > "$fixture/release.log"
[[ "$(production_release_image "$fixture/release.log")" == "$RELEASE_IMAGE" ]]
release_refused() { if production_release_image "$fixture/release.log" >/dev/null; then echo "Accepted: $CHANNEL_INFO" >&2; exit 1; fi; }
( PULL=fail; release_refused )
( CHANNEL_INFO='|ghcr.io/cristake007/fluidweb@sha256:2222222222222222222222222222222222222222222222222222222222222222'; release_refused )
( CHANNEL_INFO='latest|ghcr.io/cristake007/fluidweb@sha256:2222222222222222222222222222222222222222222222222222222222222222'; release_refused )
( CHANNEL_INFO='<no value>|ghcr.io/cristake007/fluidweb@sha256:2222222222222222222222222222222222222222222222222222222222222222'; release_refused )
( CHANNEL_INFO='v1.1-alpha|ghcr.io/other/fluidweb@sha256:2222222222222222222222222222222222222222222222222222222222222222'; release_refused )
( CHANNEL_INFO='v1.1-alpha|'; release_refused )
# An unreadable channel stops a new installation before any file is written.
mkdir "$fixture/unreadable"
cp -a -- "$directory" "$fixture/unreadable/$name"
out="$( (PULL=fail; production_install "$name" "$fixture/unreadable/$name" "$ROOT") 2>&1)" && exit 1
[[ "$out" == *'could not be read from ghcr.io/cristake007/fluidweb:alpha'* ]]
[[ ! -e "$fixture/unreadable/$name/production.env" ]]
production_install "$name" "$directory" "$ROOT"
nginx_render_production "$name" "$directory" "$ROOT" > "$fixture/production-vhost.conf"
grep -Fxq "# Managed FluidWeb Production instance: $name" "$fixture/production-vhost.conf"
grep -Fxq '    server_name app.example.com;' "$fixture/production-vhost.conf"
grep -Fxq '        proxy_pass http://127.0.0.1:8124;' "$fixture/production-vhost.conf"
if grep -Eq 'listen 443|ssl_certificate|certbot' "$fixture/production-vhost.conf"; then exit 1; fi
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
[[ "$config" == *"$RELEASE_IMAGE"* ]]
[[ "$config" == *'host_ip: 127.0.0.1'* && "$config" == *'target: 9080'* ]]
printf '%s\n' 'FLUIDWEB_PRODUCTION_PORT=8125' > "$directory/production.env"
if reinstall_check_runtime "$name" "$directory" "$ROOT" Production; then exit 1; fi
printf '%s\n' "FLUIDWEB_IMAGE=$RELEASE_IMAGE" 'FLUIDWEB_PRODUCTION_PORT=8124' > "$directory/production.env"
printf '%s\n' changed > "$directory/secrets/production-database-password"
if reinstall_check_runtime "$name" "$directory" "$ROOT" Production; then exit 1; fi
docker_install_command() {
  [[ "$*" == *'--pull never --network host --entrypoint curl'* && "$*" == *"$RELEASE_IMAGE"* ]] || return 1
  case "$*" in
    *'http://127.0.0.1/api/health/ready') printf '%s' '{"status":"UP"}' ;;
    *'http://127.0.0.1/') printf '%s' '<app-root></app-root>' ;;
    *) return 1 ;;
  esac
}
nginx_production_http_check app.example.com / angular "$RELEASE_IMAGE"
nginx_production_http_check app.example.com /api/health/ready api "$RELEASE_IMAGE"
# During a Production update the check carries the maintenance token.
(
  nginx_check_token="$(printf 'f%.0s' {1..32})"
  docker_install_command() {
    [[ "$*" == *"-H X-FluidWeb-Update-Check: $nginx_check_token http://127.0.0.1/"* ]] || return 1
    printf '%s' '<app-root></app-root>'
  }
  nginx_production_http_check app.example.com / angular "$RELEASE_IMAGE"
)
if nginx_production_http_check app.example.com / angular 'ghcr.io/other/fluidweb:v1@sha256:'"${RELEASE_IMAGE##*sha256:}"; then exit 1; fi
printf '%s\n' 'Production image tests passed.'

#!/usr/bin/env bash
# Production update (BOOT-020): success, automatic rollback after a failed
# start or failed checks, failed rollback, and refusals that change nothing.
# No Docker, Nginx, sudo or /opt/fluidweb access: infrastructure is stubbed.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT_DIR="$ROOT/scripts"
for lib in log ui docker progress instance_config database production nginx reinstall lifecycle uninstall backup health update; do
  source "$SCRIPT_DIR/lib/$lib.sh"
done
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
trap 'echo "production-update.sh: failed at line $LINENO" >&2' ERR
DOCKER_ACCESS=direct
requirements_port() { return 0; }
assert_contains() { [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n%s\n' "$2" "$1" >&2; exit 1; }; }
assert_absent() { [[ "$1" != *"$2"* ]] || { printf 'Unexpected output: %s\n%s\n' "$2" "$1" >&2; exit 1; }; }

OLD_IMAGE="ghcr.io/cristake007/fluidweb:v1.1-alpha@sha256:$(printf '1%.0s' {1..64})"
NEW_IMAGE="ghcr.io/cristake007/fluidweb:v1.2-alpha@sha256:$(printf '2%.0s' {1..64})"
DB_ID="$(printf 'd%.0s' {1..64})"
APP_ID="$(printf 'e%.0s' {1..64})"
ops="$fixture/ops"
statedir="$fixture/state"
backups="$fixture/backups"
setting() { cat "$statedir/$1" 2>/dev/null || true; }
set_state() { mkdir -p "$statedir"; printf '%s\n' "$2" > "$statedir/$1"; }
record() { printf '%s\n' "$*" >> "$ops"; }
saved() { production_saved_image "$directory"; }

# A completed, healthy Production instance on the old release.
new_instance() {
  directory="$fixture/$1/fluidweb-prod"
  mkdir -p "$fixture/$1"
  instance_prepare Production fluidweb-prod "$directory" app.example.com 8124 "$ROOT" >/dev/null
  cp -- "$ROOT/compose.yaml" "$directory/compose.yaml"
  printf '%s\n' 'POSTGRES_IMAGE=postgres:18.7-trixie' > "$directory/.env"
  printf '%s\n' DATABASE_STATE=ready > "$directory/database.ready"
  cp -- "$directory/secrets/database-password" "$directory/secrets/production-database-password"
  chmod 644 -- "$directory/secrets/production-database-password"
  cp -- "$ROOT/scripts/templates/compose/production.yaml" "$directory/compose.production.yaml"
  printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=8124\n' "$OLD_IMAGE" > "$directory/production.env"
  printf '%s\n' PRODUCTION_STATE=ready > "$directory/production.ready"
  printf '%s\n' 'server {}' > "$directory/nginx.conf"
  printf '%s\n' INSTALLATION_STATE=complete > "$directory/installation.ready"
  cp -- "$directory/production.env" "$fixture/$1.env"
  rm -rf -- "$statedir" "$ops" "$backups"
  mkdir -m 700 "$backups"
  set_state app 'running|healthy'
  : > "$ops"
}

instance_slot_path() { printf '%s\n' "$directory"; }
reinstall_check_resources() { printf '%s|%s|\n' "$DB_ID" "$APP_ID"; }
lifecycle_container_state() {
  if [[ "$1" == "$DB_ID" ]]; then printf '%s\n' 'running|healthy'; else setting app; fi
}
lifecycle_stop_service() { record "stop $2"; set_state app 'exited|none'; }
lifecycle_start_service() { record "start $2"; set_state app 'running|healthy'; }
# The release named in bad_release starts but fails every application check.
release_ok() { [[ "$(saved)" != "$(setting bad_release)" ]]; }
health_database_query() { return 0; }
health_backend_http() { release_ok; }
health_production_frontend_http() { release_ok; }
health_nginx_vhost() { return 0; }
platform_production_health_check() { release_ok; }
docker_install_command() {
  case "$2" in
    pull) record "pull $3"; [[ "$(setting fail)" != pull ]] ;;
    *) return 1 ;;
  esac
}
production_compose() {
  case "$3 $4" in
    'up -d')
      [[ "$*" == *'--pull never'* && "$*" == *'--force-recreate'* && "$*" == *' fluidweb' ]] || return 1
      record "up $(saved)"
      if [[ "$(saved)" == "$(setting fail_start)" ]]; then set_state app 'exited|none'; return 1; fi
      set_state app 'running|healthy' ;;
    *) return 1 ;;
  esac
}
backup_storage() { printf '%s\n' "$backups"; }
backup_create_bundle() {
  record backup
  [[ "$(setting app)" == 'exited|none' && "$7" == pre-update ]] || return 1
  [[ "$(setting fail)" != backup ]] || return 1
  mkdir -m 700 "$backups/20261217T120000Z-abcdefgh"
  cp -- "$2/production.env" "$backups/20261217T120000Z-abcdefgh/production.env"
  printf '%s\n' "$backups/20261217T120000Z-abcdefgh"
}
# Restore requires the configuration of the backup, as the real check does.
backup_restore() {
  record "restore $5"
  [[ "$5" == "$6" && "$3" == Production ]] || return 1
  cmp -s -- "$2/production.env" "$backups/$5/production.env" || return 1
  [[ "$(setting fail)" != restore ]]
}
update() { production_update_apply fluidweb-prod "$directory" "$1" 2>&1; }
history_statuses() { cut -f2 "$directory/update-history.tsv" | paste -sd' '; }
expect_ops() { [[ "$(cat "$ops")" == "$1" ]] || { printf 'Expected:\n%s\nActual:\n%s\n' "$1" "$(cat "$ops")" >&2; exit 1; }; }

# 1. Success: download first, stop, back up, switch, start, check.
new_instance ok
out="$(update "$NEW_IMAGE")"
assert_contains "$out" 'Safety backup: 20261217T120000Z-abcdefgh'
assert_contains "$out" 'Application update completed.'
expect_ops "$(printf '%s\n' "pull $NEW_IMAGE" 'stop Application' backup "up $NEW_IMAGE")"
[[ "$(saved)" == "$NEW_IMAGE" && "$(setting app)" == 'running|healthy' ]]
[[ "$(history_statuses)" == 'STARTED BACKUP_READY COMPLETED' ]]
[[ "$(stat -c %a -- "$directory/production.env")" == 600 ]]
grep -Fq "Release image replaced: $OLD_IMAGE -> $NEW_IMAGE" "$directory/production.log"
# The same release again is refused.
: > "$ops"
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'This release is already installed.'
[[ ! -s "$ops" ]]

# 2. The new release starts but fails its checks: everything comes back.
new_instance checks
set_state bad_release "$NEW_IMAGE"
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'The new release failed its health checks.'
assert_contains "$out" 'The previous release and its data were restored. The application is running.'
assert_contains "$out" 'Safety backup: 20261217T120000Z-abcdefgh'
assert_contains "$out" "Log: $directory/production.log"
expect_ops "$(printf '%s\n' "pull $NEW_IMAGE" 'stop Application' backup "up $NEW_IMAGE" \
  'stop Application' 'restore 20261217T120000Z-abcdefgh' "up $OLD_IMAGE")"
[[ "$(saved)" == "$OLD_IMAGE" && "$(setting app)" == 'running|healthy' ]]
cmp -s -- "$directory/production.env" "$fixture/checks.env"
[[ "$(history_statuses)" == 'STARTED BACKUP_READY FAILED_RECOVERED' ]]
grep -Fq "Release image restored: $OLD_IMAGE" "$directory/production.log"

# 3. The new release does not start: same recovery.
new_instance start
set_state fail_start "$NEW_IMAGE"
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'The new release did not become ready.'
assert_contains "$out" 'The previous release and its data were restored.'
[[ "$(saved)" == "$OLD_IMAGE" && "$(setting app)" == 'running|healthy' ]]
[[ "$(history_statuses)" == 'STARTED BACKUP_READY FAILED_RECOVERED' ]]

# 4. Recovery fails too: the application stays stopped, the backup is kept.
new_instance recovery
set_state bad_release "$NEW_IMAGE"
set_state fail restore
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'Automatic recovery failed. The application was left stopped.'
assert_contains "$out" 'Safety backup: 20261217T120000Z-abcdefgh'
assert_absent "$out" 'The application is running.'
[[ "$(setting app)" == 'exited|none' && -d "$backups/20261217T120000Z-abcdefgh" ]]
[[ "$(history_statuses)" == 'STARTED BACKUP_READY RECOVERY_REQUIRED' ]]

# 5. The safety backup fails: the release is not changed, the old one restarts.
new_instance backup
set_state fail backup
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'Safety backup failed.'
assert_contains "$out" 'The release was not changed. The application was started again.'
expect_ops "$(printf '%s\n' "pull $NEW_IMAGE" 'stop Application' backup 'start Application')"
[[ "$(saved)" == "$OLD_IMAGE" && "$(setting app)" == 'running|healthy' ]]
[[ "$(history_statuses)" == 'STARTED FAILED_RECOVERED' ]]

# 6. Download fails: nothing stops and nothing changes.
new_instance pull
set_state fail pull
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'New release download failed. Nothing was changed.'
expect_ops "pull $NEW_IMAGE"
[[ "$(saved)" == "$OLD_IMAGE" && ! -e "$directory/update-history.tsv" ]]

# 7. Refusals before any change.
new_instance unhealthy
set_state app 'running|unhealthy'
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'must be running and healthy before an update. Nothing was changed.'
[[ ! -s "$ops" && "$(saved)" == "$OLD_IMAGE" ]]
new_instance unfinished
rm -- "$directory/installation.ready"
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'Only a completed installation can be updated.'
[[ ! -s "$ops" ]]
new_instance invalid
out="$(update 'ghcr.io/other/fluidweb:v1.2-alpha@sha256:'"$(printf '2%.0s' {1..64})")" && exit 1
[[ ! -s "$ops" && "$(saved)" == "$OLD_IMAGE" ]]
# Another update holds the lock.
new_instance locked
exec {held}>>"$directory/update.lock"
chmod 600 -- "$directory/update.lock"
flock -n "$held"
out="$(update "$NEW_IMAGE")" && exit 1
assert_contains "$out" 'Another update is running.'
[[ ! -s "$ops" ]]
exec {held}>&-

# 8. Labels shown on the Update screen.
[[ "$(production_release_label "$NEW_IMAGE")" == 'v1.2-alpha (sha256:222222222222)' ]]
[[ "$(production_release_label '')" == unknown ]]
printf '%s\n' 'Production update tests passed.'

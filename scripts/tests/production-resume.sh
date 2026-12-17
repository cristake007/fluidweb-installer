#!/usr/bin/env bash
# Production: saved release image after an installer digest change, invalid
# images, and Resume installation after a failure at every stage.
# No Docker, Nginx, sudo or /opt/fluidweb access: infrastructure is stubbed.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT_DIR="$ROOT/scripts"
for lib in log ui docker progress instance_config database production nginx reinstall lifecycle uninstall backup admin; do
  source "$SCRIPT_DIR/lib/$lib.sh"
done
source "$SCRIPT_DIR/menus/installation.sh"
source "$SCRIPT_DIR/menus/management.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
UI_ALTERNATE=0
DOCKER_ACCESS=direct
requirements_port() { return 0; }
assert_contains() { [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n%s\n' "$2" "$1" >&2; exit 1; }; }
assert_absent() { [[ "$1" != *"$2"* ]] || { printf 'Unexpected output: %s\n%s\n' "$2" "$1" >&2; exit 1; }; }
fingerprint() { sha256sum "$1/instance.conf" "$1"/secrets/database-password "$1"/secrets/postgres-admin-password "$1"/secrets/app-secret; }

OLD_IMAGE='ghcr.io/cristake007/fluidweb:v1.0-alpha@sha256:1111111111111111111111111111111111111111111111111111111111111111'
# The current alpha release, as the registry would report it.
RELEASE_IMAGE='ghcr.io/cristake007/fluidweb:v1.1-alpha@sha256:2222222222222222222222222222222222222222222222222222222222222222'
production_release_image() { [[ ! -e "$fixture/registry-down" ]] && printf '%s\n' "$RELEASE_IMAGE"; }
new_instance() {
  local directory="$fixture/$1"
  instance_prepare Production fluidweb-prod "$directory" app.example.com 8124 "$ROOT" >/dev/null
  cp -- "$ROOT/compose.yaml" "$directory/compose.yaml"
  printf '%s\n' 'POSTGRES_IMAGE=postgres:18.7-trixie' > "$directory/.env"
}
installed_files() {
  local directory="$1" image="$2"
  printf '%s\n' DATABASE_STATE=ready > "$directory/database.ready"
  cp -- "$directory/secrets/database-password" "$directory/secrets/production-database-password"
  chmod 644 -- "$directory/secrets/production-database-password"
  cp -- "$ROOT/scripts/templates/compose/production.yaml" "$directory/compose.production.yaml"
  printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=8124\n' "$image" > "$directory/production.env"
}

# 1. An instance installed with an older digest stays manageable.
mkdir "$fixture/old"
old="$fixture/old/fluidweb-prod"
instance_prepare Production fluidweb-prod "$old" app.example.com 8124 "$ROOT" >/dev/null
cp -- "$ROOT/compose.yaml" "$old/compose.yaml"
printf '%s\n' 'POSTGRES_IMAGE=postgres:18.7-trixie' > "$old/.env"
installed_files "$old" "$OLD_IMAGE"
printf '%s\n' PRODUCTION_STATE=ready > "$old/production.ready"
reinstall_check_runtime fluidweb-prod "$old" "$ROOT" Production
[[ "$(production_saved_image "$old")" == "$OLD_IMAGE" ]]
(
  reinstall_check_resources() { printf '%s\n' "$(printf 'a%.0s' {1..64})||"; }
  [[ "$(SCRIPT_DIR="$SCRIPT_DIR" lifecycle_verified_ids fluidweb-prod "$old" Production)" == "$(printf 'a%.0s' {1..64})||" ]]
)
# Host routing checks run the instance's own image, never the installer default.
(
  docker_install_command() {
    [[ "$*" == *" $OLD_IMAGE "* && "$*" != *"$RELEASE_IMAGE"* ]] || return 1
    case "$*" in
      *'http://127.0.0.1/api/health/ready') printf '%s' '{"status":"UP"}' ;;
      *'http://127.0.0.1/') printf '%s' '<app-root></app-root>' ;;
      *) return 1 ;;
    esac
  }
  platform_production_health_check fluidweb-prod "$old" "$ROOT"
)
# Backups record the instance's saved image as its release.
(
  test_backups="$fixture/backups"
  mkdir -m 700 "$test_backups"
  backup_storage() { printf "%s\n" "$test_backups"; }
  backup_custom_ready() { mkdir -p -m 700 "$1/custom"; }
  uninstall_no_host_mounts() { return 0; }
  backup_image_id() { printf 'sha256:%s\n' "$(printf 'b%.0s' {1..64})"; }
  backup_verify_dump() { return 0; }
  docker_install_command() { [[ "$*" == *pg_dump* ]] && printf '%s\n' dump-data; }
  path="$(backup_create_bundle fluidweb-prod "$old" Production "$ROOT" db '' manual)"
  [[ "$(instance_conf_value "$path/manifest.conf" APPLICATION_RELEASE)" == "$OLD_IMAGE" ]]
)

# 2. Invalid saved images and mismatched ports are refused.
for bad in \
    'ghcr.io/other/fluidweb:v1.0-alpha@sha256:1111111111111111111111111111111111111111111111111111111111111111' \
    'docker.io/cristake007/fluidweb:v1.0-alpha@sha256:1111111111111111111111111111111111111111111111111111111111111111' \
    'ghcr.io/cristake007/fluidweb:v1.0-alpha' \
    'ghcr.io/cristake007/fluidweb@sha256:1111111111111111111111111111111111111111111111111111111111111111' \
    'ghcr.io/cristake007/fluidweb:v1.0-alpha@sha256:111111111111111111111111111111111111111111111111111111111111111' \
    'ghcr.io/cristake007/fluidweb:v1.0-alpha@sha256:111111111111111111111111111111111111111111111111111111111111111G' \
    'ghcr.io/cristake007/fluidweb:v1;rm@sha256:1111111111111111111111111111111111111111111111111111111111111111' \
    'ghcr.io/cristake007/fluidweb:latest@sha256:1111111111111111111111111111111111111111111111111111111111111111 --privileged'; do
  if production_image_valid "$bad"; then echo "accepted: $bad" >&2; exit 1; fi
  printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=8124\n' "$bad" > "$old/production.env"
  if reinstall_check_runtime fluidweb-prod "$old" "$ROOT" Production; then echo "runtime accepted: $bad" >&2; exit 1; fi
  if nginx_production_http_check app.example.com / angular "$bad"; then exit 1; fi
done
printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=8125\n' "$OLD_IMAGE" > "$old/production.env"
if reinstall_check_runtime fluidweb-prod "$old" "$ROOT" Production; then exit 1; fi
printf 'FLUIDWEB_IMAGE=%s\nFLUIDWEB_PRODUCTION_PORT=8124\nEXTRA=1\n' "$OLD_IMAGE" > "$old/production.env"
if reinstall_check_runtime fluidweb-prod "$old" "$ROOT" Production; then exit 1; fi
rm -- "$old/production.env"
if reinstall_check_runtime fluidweb-prod "$old" "$ROOT" Production; then exit 1; fi
if nginx_production_http_check app.example.com / angular ''; then exit 1; fi
printf '%s\n' 'Saved release image tests passed.'

# 3. Resume installation, with infrastructure stubbed at its boundaries.
ops="$fixture/ops"
state="$fixture/state"
DB_ID="$(printf 'd%.0s' {1..64})"
APP_ID="$(printf 'e%.0s' {1..64})"
setting() { cat "$state/$1" 2>/dev/null || true; }
set_state() { mkdir -p "$state"; printf '%s\n' "$2" > "$state/$1"; }
record() { printf '%s\n' "$*" >> "$ops"; }
select_docker_access() { return 0; }
reinstall_check_resources() {
  case "$(setting docker)" in
    absent) printf '%s\n' absent ;;
    db) printf '%s||\n' "$DB_ID" ;;
    app) printf '%s|%s|\n' "$DB_ID" "$APP_ID" ;;
    *) return 1 ;;
  esac
}
lifecycle_start_service() { record "start $2"; }
database_install() {
  record "database_install $1"
  [[ ! -e "$2/compose.yaml" && ! -e "$2/database.log" ]] || return 1
  cp -- "$ROOT/compose.yaml" "$2/compose.yaml"
  printf '%s\n' 'POSTGRES_IMAGE=postgres:18.7-trixie' > "$2/.env"
  printf '%s\n' DATABASE_STATE=ready > "$2/database.ready"
  set_state docker db
}
database_compose() {
  local pw
  case "$*" in
    *'SELECT count(*)'*) record role_count; setting roles ;;
    *'psql -X -q'*) cat >/dev/null; record create_role; set_state roles 1 ;;
    *'sh -c'*)
      IFS= read -r pw
      [[ "$pw" == "$(cat "$2/secrets/database-password")" ]] || return 1
      record verify_database
      [[ "$(setting schema)" == empty && "$(setting roles)" == 1 ]] && printf '%s\n' t ;;
    *) return 1 ;;
  esac
}
production_compose() {
  case "$3 $4" in
    'config --quiet') record "compose_config $(production_saved_image "$2")" ;;
    'pull fluidweb') record pull; [[ "$(setting fail)" != pull ]] ;;
    'up -d') record up; set_state docker app ;;
    'exec -T')
      case "$*" in
        *'/api/health/ready') printf '%s' '{"status":"UP"}' ;;
        *'http://127.0.0.1:9080/') printf '%s' '<app-root></app-root>' ;;
      esac ;;
    'logs --no-color') ;;
    *) return 1 ;;
  esac
}
nginx_install() {
  record nginx
  [[ "$(setting fail)" != nginx ]] || { echo 'Fixture Nginx failure'; return 1; }
  [[ "$(cat "$2/production.ready")" == PRODUCTION_STATE=ready ]] || return 1
  printf '%s\n' 'server {}' > "$2/nginx.conf"
  set_state vhost installed
}
production_vhost_installed() { [[ -f "$2/nginx.conf" && "$(setting vhost)" == installed ]]; }
platform_production_health_check() {
  record final
  [[ "$(setting fail)" != final ]] || { echo 'Fixture HTTP check failure'; return 1; }
}
admin_account() {
  record "admin $1"
  case "$(setting admin)" in
    fail) echo 'Fixture admin diagnostics'; return 1 ;;
    exists) return 3 ;;
    *) set_state admin exists; printf '%s\n' Resume-Admin-Pass ;;
  esac
}
resume() {
  : > "$ops"
  resume_installation_action fluidweb-prod "$1" Production < /dev/null 2>&1
}
expect_ops() {
  local expected="$1"
  [[ "$(cat "$ops")" == "$expected" ]] || { printf 'Operations:\n%s\nExpected:\n%s\n' "$(cat "$ops")" "$expected" >&2; exit 1; }
}

# 3a. Failure at the Database stage: container exists, schema not verifiable.
mkdir "$fixture/r1"; directory="$fixture/r1/fluidweb-prod"; new_instance r1/fluidweb-prod
before="$(fingerprint "$directory")"
rm -rf "$state"; set_state docker db; set_state roles 0; set_state schema nonempty
[[ "$(production_resume_stage fluidweb-prod "$directory" "$ROOT")" == database ]]
out="$(resume "$directory")"
assert_contains "$out" "$(printf '%-22s %s' 'Resume from:' Database)"
assert_contains "$out" 'could not be verified safely. Nothing was deleted or recreated.'
assert_contains "$out" '[ FAILED ]'
assert_absent "$out" 'ALPHA APPLICATION READY'
[[ ! -e "$directory/database.ready" && -f "$directory/compose.yaml" ]]
expect_ops $'start Database\nrole_count\ncreate_role\nverify_database'
# Second attempt: role already created; no second CREATE ROLE, then all stages.
set_state schema empty
out="$(resume "$directory")"
assert_contains "$out" 'ALPHA APPLICATION READY'
expect_ops "$(printf '%s\n' 'start Database' role_count verify_database 'start Database' \
  "compose_config $RELEASE_IMAGE" pull up 'start Database' 'start Application' nginx \
  'start Database' 'start Application' final 'admin create')"
production_installation_complete "$directory"
[[ "$(fingerprint "$directory")" == "$before" ]]
[[ "$(production_saved_image "$directory")" == "$RELEASE_IMAGE" ]]
# A completed installation is not reinstalled by Resume.
out="$(resume "$directory")"
assert_contains "$out" 'already complete. Resume is not available.'
[[ ! -s "$ops" ]]
if production_resume_stage fluidweb-prod "$directory" "$ROOT" 2>/dev/null; then exit 1; fi
if out="$(database_resume fluidweb-prod "$directory" "$ROOT" 2>&1)"; then exit 1; fi
if out="$(production_resume fluidweb-prod "$directory" "$ROOT" 2>&1)"; then exit 1; fi

# 3b. Database stage interrupted before any Docker resource existed.
mkdir "$fixture/r2"; directory="$fixture/r2/fluidweb-prod"; new_instance r2/fluidweb-prod
printf '%s\n' partial > "$directory/database.log"
before="$(fingerprint "$directory")"
rm -rf "$state"; set_state docker absent
out="$(resume "$directory")"
assert_contains "$out" 'ALPHA APPLICATION READY'
[[ "$(head -n 1 "$ops")" == 'database_install fluidweb-prod' ]]
[[ "$(fingerprint "$directory")" == "$before" ]]

# 3c. Unverifiable Docker resources stop Resume before any change.
mkdir "$fixture/r3"; directory="$fixture/r3/fluidweb-prod"; new_instance r3/fluidweb-prod
rm -rf "$state"; set_state docker unknown
out="$(resume "$directory")"
assert_contains "$out" 'Docker resources of this instance could not be verified. Nothing was changed.'
[[ ! -s "$ops" && ! -e "$directory/database.ready" ]]

# 3d. A defective saved image whose application was never ready is replaced
# by the current alpha release at Resume. Secrets, configuration and data stay.
mkdir "$fixture/r4"; directory="$fixture/r4/fluidweb-prod"; new_instance r4/fluidweb-prod
installed_files "$directory" "$OLD_IMAGE"
before="$(fingerprint "$directory")"
secret_before="$(sha256sum "$directory/secrets/production-database-password")"
rm -rf "$state"; set_state docker db; set_state fail pull
[[ "$(production_resume_stage fluidweb-prod "$directory" "$ROOT")" == image ]]
# The registry cannot be read: stop with the reason, change nothing.
touch "$fixture/registry-down"
out="$(resume "$directory")"
rm -f -- "$fixture/registry-down"
assert_contains "$out" 'could not be read from ghcr.io/cristake007/fluidweb:alpha'
[[ "$(production_saved_image "$directory")" == "$OLD_IMAGE" ]]
out="$(resume "$directory")"
assert_contains "$out" 'Release image pull failed.'
[[ ! -e "$directory/production.ready" ]]
expect_ops $'start Database\ncompose_config '"$RELEASE_IMAGE"$'\npull'
[[ "$(production_saved_image "$directory")" == "$RELEASE_IMAGE" ]]
[[ "$(stat -c %a -- "$directory/production.env")" == 600 ]]
[[ -z "$(find "$directory" -maxdepth 1 -name '.production.env.*')" ]]
grep -Fq "Release image replaced: $OLD_IMAGE -> $RELEASE_IMAGE" "$directory/production.log"
set_state fail none
out="$(resume "$directory")"
assert_contains "$out" 'ALPHA APPLICATION READY'
[[ "$(head -n 3 "$ops")" == $'start Database\ncompose_config '"$RELEASE_IMAGE"$'\npull' ]]
[[ "$(grep -c 'Release image replaced' "$directory/production.log")" == 1 ]]
[[ "$(sha256sum "$directory/secrets/production-database-password")" == "$secret_before" ]]
[[ "$(fingerprint "$directory")" == "$before" ]]
grep -Fq 'Resuming release image stage' "$directory/production.log"
# The summary reports the image now saved for this instance.
current="${RELEASE_IMAGE##*sha256:}"; assert_contains "$out" "(sha256:${current:0:12})"
assert_absent "$out" '(sha256:111111111111)'
# Once ready, the instance keeps its image even after a newer release.
newer="ghcr.io/cristake007/fluidweb:v9.9-alpha@sha256:$(printf '9%.0s' {1..64})"
if RELEASE_IMAGE="$newer" production_resume fluidweb-prod "$directory" "$ROOT" 2>/dev/null; then exit 1; fi
[[ "$(production_saved_image "$directory")" == "$RELEASE_IMAGE" ]]

# 3e. Interrupted while writing files: only the 0600 secret copy exists.
mkdir "$fixture/r5"; directory="$fixture/r5/fluidweb-prod"; new_instance r5/fluidweb-prod
printf '%s\n' DATABASE_STATE=ready > "$directory/database.ready"
cp -- "$directory/secrets/database-password" "$directory/secrets/production-database-password"
rm -rf "$state"; set_state docker db
out="$(resume "$directory")"
assert_contains "$out" 'ALPHA APPLICATION READY'
[[ "$(stat -c %a "$directory/secrets/production-database-password")" == 644 ]]
[[ "$(production_saved_image "$directory")" == "$RELEASE_IMAGE" ]]
# A changed secret copy is refused, not overwritten.
mkdir "$fixture/r6"; directory="$fixture/r6/fluidweb-prod"; new_instance r6/fluidweb-prod
printf '%s\n' DATABASE_STATE=ready > "$directory/database.ready"
printf '%s\n' changed > "$directory/secrets/production-database-password"
rm -rf "$state"; set_state docker db
out="$(resume "$directory")"
assert_contains "$out" 'Existing Production runtime files could not be verified. Nothing was changed.'
[[ "$(cat "$directory/secrets/production-database-password")" == changed ]]

# 3f. Failure at the Nginx stage, then resume from Nginx only.
mkdir "$fixture/r7"; directory="$fixture/r7/fluidweb-prod"; new_instance r7/fluidweb-prod
installed_files "$directory" "$OLD_IMAGE"
printf '%s\n' PRODUCTION_STATE=ready > "$directory/production.ready"
before="$(fingerprint "$directory")"
rm -rf "$state"; set_state docker app; set_state fail nginx
[[ "$(production_resume_stage fluidweb-prod "$directory" "$ROOT")" == nginx ]]
out="$(resume "$directory")"
assert_contains "$out" 'Fixture Nginx failure'
assert_absent "$out" 'ALPHA APPLICATION READY'
set_state fail none
out="$(resume "$directory")"
assert_contains "$out" 'ALPHA APPLICATION READY'
expect_ops $'start Database\nstart Application\nnginx\nstart Database\nstart Application\nfinal\nadmin create'
[[ "$(fingerprint "$directory")" == "$before" ]]

# 3g. Failure at the final HTTP check, then resume runs only the final check.
mkdir "$fixture/r8"; directory="$fixture/r8/fluidweb-prod"; new_instance r8/fluidweb-prod
installed_files "$directory" "$OLD_IMAGE"
printf '%s\n' PRODUCTION_STATE=ready > "$directory/production.ready"
printf '%s\n' 'server {}' > "$directory/nginx.conf"
rm -rf "$state"; set_state docker app; set_state vhost installed; set_state fail final
[[ "$(production_resume_stage fluidweb-prod "$directory" "$ROOT")" == final ]]
out="$(resume "$directory")"
assert_contains "$out" 'Fixture HTTP check failure'
[[ ! -e "$directory/installation.ready" ]]
set_state fail none
out="$(resume "$directory")"
assert_contains "$out" 'ALPHA APPLICATION READY'
expect_ops $'start Database\nstart Application\nfinal\nadmin create'
production_installation_complete "$directory"
# The completed instance remains manageable with its own saved digest.
reinstall_check_runtime fluidweb-prod "$directory" "$ROOT" Production

# 3i. Failure at the admin stage: not complete; Resume repeats the HTTP check
# and creates the account without touching data. The password is shown once.
mkdir "$fixture/r10"; directory="$fixture/r10/fluidweb-prod"; new_instance r10/fluidweb-prod
installed_files "$directory" "$OLD_IMAGE"
printf '%s\n' PRODUCTION_STATE=ready > "$directory/production.ready"
printf '%s\n' 'server {}' > "$directory/nginx.conf"
before="$(fingerprint "$directory")"
rm -rf "$state"; set_state docker app; set_state vhost installed; set_state admin fail
out="$(resume "$directory")"
assert_contains "$out" 'The admin command failed.'
assert_contains "$out" 'choose Resume installation again.'
assert_absent "$out" 'ALPHA APPLICATION READY'
[[ ! -e "$directory/installation.ready" ]]
[[ "$(production_resume_stage fluidweb-prod "$directory" "$ROOT")" == final ]]
set_state admin none
out="$(resume "$directory")"
expect_ops $'start Database\nstart Application\nfinal\nadmin create'
assert_contains "$out" $'Login data/information to your FluidWeb instance:\nURL: http://'
assert_contains "$out" $'Username: admin\nPassword: Resume-Admin-Pass'
[[ "$(grep -c Resume-Admin-Pass <<< "$out")" == 1 ]]
if grep -rqF Resume-Admin-Pass "$fixture"; then echo 'Password found in a file' >&2; exit 1; fi
production_installation_complete "$directory"
[[ "$(fingerprint "$directory")" == "$before" ]]

# 3h. Inconsistent states are refused without changes.
mkdir "$fixture/r9"; directory="$fixture/r9/fluidweb-prod"; new_instance r9/fluidweb-prod
installed_files "$directory" "$OLD_IMAGE"
rm -- "$directory/database.ready"
rm -rf "$state"; set_state docker db
if production_resume_stage fluidweb-prod "$directory" "$ROOT" 2>/dev/null; then exit 1; fi
printf '%s\n' DATABASE_STATE=ready > "$directory/database.ready"
set_state docker absent
out="$(production_resume_stage fluidweb-prod "$directory" "$ROOT" 2>&1)" && exit 1
assert_contains "$out" 'container is missing'

# 4. Manage shows Resume only for an unfinished Production installation.
(
  lifecycle_status() { printf '%s\n' Healthy; }
  instance_action() { printf 'ACTION:%s\n' "$1"; }
  out="$(printf 'resume\nback\n' | manage_instance fluidweb-prod Production "$fixture/r9/fluidweb-prod")"
  assert_contains "$out" 'Resume installation'
  assert_contains "$out" 'ACTION:Resume installation'
  out="$(printf 'back\n' | manage_instance fluidweb-prod Production "$fixture/r8/fluidweb-prod")"
  assert_absent "$out" 'Resume installation'
  for label in Start Stop Restart 'View logs' 'Health check' Uninstall; do assert_contains "$out" "$label"; done
  out="$(printf 'back\n' | manage_instance fluidweb-dev Development "$fixture/r9/fluidweb-prod")"
  assert_absent "$out" 'Resume installation'
)
printf '%s\n' 'Production resume tests passed.'

#!/usr/bin/env bash
# fluidweb-admin through the installer: exit codes, the password channel and
# the installation summary. Docker is simulated; no container is started.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT_DIR="$ROOT/scripts"
for lib in log ui docker progress instance_config reinstall production lifecycle admin; do
  source "$SCRIPT_DIR/lib/$lib.sh"
done
source "$SCRIPT_DIR/menus/installation.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
UI_ALTERNATE=0
DOCKER_ACCESS=direct
assert_contains() { [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n%s\n' "$2" "$1" >&2; exit 1; }; }
assert_absent() { [[ "$1" != *"$2"* ]] || { printf 'Unexpected output: %s\n%s\n' "$2" "$1" >&2; exit 1; }; }
PASS='Gen3rated-Admin-Pa55'
dev="$fixture/fluidweb-dev"
prod="$fixture/fluidweb-prod"
mkdir -m 700 "$dev" "$prod"
printf '%s\n' INSTANCE_NAME=fluidweb-dev ENVIRONMENT=Development DOMAIN=127.0.0.1 > "$dev/instance.conf"
printf '%s\n' INSTANCE_NAME=fluidweb-prod ENVIRONMENT=Production DOMAIN=app.example.com > "$prod/instance.conf"
: > "$dev/backend.log"
: > "$prod/production.log"
IDS='db|app|'
STATE='running|healthy'
FAKE_RC=0
FAKE_OUTPUT="$PASS"
lifecycle_verified_ids() { printf '%s\n' "$IDS"; }
lifecycle_container_state() { printf '%s\n' "$STATE"; }
docker_install_command() {
  printf '%s\n' "$*" >> "$fixture/docker-calls"
  [[ "$1 $2 $3 $4" == 'direct exec app fluidweb-admin' && $# == 5 ]] || return 99
  printf '%s\n' "Fixture diagnostics for $5" >&2
  if (( FAKE_RC == 0 )); then printf '%s\n' "$FAKE_OUTPUT"; fi
  return "$FAKE_RC"
}
code() {
  local rc=0
  output="$(admin_account "$@" 2>"$fixture/stderr")" || rc=$?
  [[ ! -s "$fixture/stderr" ]] || { echo 'admin_account wrote to stderr' >&2; exit 1; }
  printf '%s\n' "$rc"
}

# Exit codes. Only success prints, and only the password.
[[ "$(code create fluidweb-prod "$prod" Production)" == 0 ]]
output="$(admin_account create fluidweb-prod "$prod" Production)"
[[ "$output" == "$PASS" ]]
grep -Fq 'Fixture diagnostics for create' "$prod/production.log"
for rc in 1 3 4; do
  FAKE_RC="$rc"
  [[ "$(code reset-password fluidweb-prod "$prod" Production)" == "$rc" ]]
  [[ -z "$(admin_account reset-password fluidweb-prod "$prod" Production || :)" ]]
done
FAKE_RC=2; [[ "$(code create fluidweb-prod "$prod" Production)" == 1 ]]
# An image without the command: docker exec reports 126 or 127.
FAKE_RC=127; [[ "$(code create fluidweb-prod "$prod" Production)" == 5 ]]
FAKE_RC=126; [[ "$(code create fluidweb-prod "$prod" Production)" == 5 ]]
FAKE_RC=0
# Malformed stdout is never shown as a password.
FAKE_OUTPUT=$'two\nlines'; [[ "$(code create fluidweb-prod "$prod" Production)" == 1 ]]
[[ -z "$(admin_account create fluidweb-prod "$prod" Production || :)" ]]
FAKE_OUTPUT='has space'; [[ "$(code create fluidweb-prod "$prod" Production)" == 1 ]]
FAKE_OUTPUT="$PASS"
# Unknown commands and other users are refused before Docker is called.
: > "$fixture/docker-calls"
[[ "$(code disable-mfa fluidweb-prod "$prod" Production)" == 1 ]]
[[ "$(code 'create --user other' fluidweb-prod "$prod" Production)" == 1 ]]
# The application must exist and be healthy.
STATE='running|starting'; [[ "$(code create fluidweb-prod "$prod" Production)" == 6 ]]
STATE='running|healthy'; IDS=absent; [[ "$(code create fluidweb-prod "$prod" Production)" == 6 ]]
IDS='db||'; [[ "$(code create fluidweb-prod "$prod" Production)" == 6 ]]
[[ ! -s "$fixture/docker-calls" ]]
IDS='db|app|frontend'
# Development runs the command in the backend container and logs to backend.log.
[[ "$(code create fluidweb-dev "$dev" Development)" == 0 ]]
grep -Fq 'Fixture diagnostics for create' "$dev/backend.log"
# Error text for each failure code.
assert_contains "$(admin_account_error 5 "$prod" Production)" 'does not include the fluidweb-admin command'
assert_contains "$(admin_account_error 6 "$prod" Production)" 'not running'
assert_contains "$(admin_account_error 1 "$dev" Development)" "See $dev/backend.log."
printf '%s\n' 'Admin command codes passed.'

# Development installation: the password appears once, in the summary only.
rm -f -- "$dev/backend.log"; : > "$dev/backend.log"
for operation in backend_install frontend_install nginx_install platform_health_check; do
  eval "$operation() { printf '%s\n' 'stage ok'; }"
done
dev_install() {
  ui_progress_init Backend Frontend Nginx 'HTTP checks' 'Administrator account'
  install_development_application fluidweb-dev "$dev" "$ROOT" 0 2>&1
}
out="$(dev_install)"
assert_contains "$out" $'Login data/information to your FluidWeb instance:\nURL: http://127.0.0.1\nUsername: admin\nPassword: '"$PASS"
assert_contains "$out" 'The password is shown only once. Copy it now.'
assert_contains "$out" 'If it is lost, use Manage > Reset password.'
[[ "$(grep -c -- "$PASS" <<< "$out")" == 1 ]]
assert_absent "$out" 'Fixture diagnostics'
assert_absent "$out" 'schema is not'
[[ -z "${INSTALL_ADMIN_PASSWORD:-}" ]]
if grep -rqF -- "$PASS" "$fixture"; then echo 'Password found in a file' >&2; exit 1; fi
# The account already exists: the password is not changed or shown.
FAKE_RC=3
out="$(dev_install)"
assert_contains "$out" $'Username: admin\nPassword: use Manage > Reset password'
assert_contains "$out" 'Its password was not changed.'
assert_absent "$out" "$PASS"
# A failed admin stage stops before the summary and names the log.
FAKE_RC=1
out="$(dev_install)"
assert_contains "$out" "The admin command failed. See $dev/backend.log."
assert_contains "$out" 'Administrator account'
assert_contains "$out" '[ FAILED ]'
assert_absent "$out" 'INSTALLATION COMPLETE'
FAKE_RC=0
printf '%s\n' 'Admin installation summary tests passed.'

# Manage > Reset password: only the admin account, confirmation first.
source "$SCRIPT_DIR/menus/management.sh"
select_docker_access() { return 0; }
calls="$fixture/admin-calls"
reset_screen() {
  : > "$calls"
  printf '%s\n' "$@" | reset_password_action fluidweb-prod "$prod" Production 2>&1
}
admin_account() {
  printf '%s\n' "$1 $2" >> "$calls"
  case "$1:$(cat "$fixture/admin-mode")" in
    reset-password:ok|create:*) printf '%s\n' 'New-Reset-Pa55' ;;
    reset-password:missing) return 4 ;;
    reset-password:old) return 5 ;;
    *) return 1 ;;
  esac
}
printf ok > "$fixture/admin-mode"
out="$(reset_screen back)"
assert_contains "$out" 'Manage / fluidweb-prod / Reset password'
assert_contains "$out" 'Reset admin password'
[[ ! -s "$calls" ]]
out="$(reset_screen confirm)"
[[ "$(cat "$calls")" == 'reset-password fluidweb-prod' ]]
assert_contains "$out" $'Username: admin\nPassword: New-Reset-Pa55'
assert_contains "$out" 'shown only once'
# Code 4: offer creation; Cancel creates nothing.
printf missing > "$fixture/admin-mode"
out="$(reset_screen confirm back)"
assert_contains "$out" 'Create admin account'
assert_absent "$out" 'New-Reset-Pa55'
[[ "$(cat "$calls")" == 'reset-password fluidweb-prod' ]]
out="$(reset_screen confirm create)"
[[ "$(cat "$calls")" == $'reset-password fluidweb-prod\ncreate fluidweb-prod' ]]
assert_contains "$out" $'Username: admin\nPassword: New-Reset-Pa55'
# An image without the command asks for a newer application version.
printf old > "$fixture/admin-mode"
out="$(reset_screen confirm)"
assert_contains "$out" 'A newer application version is required.'
assert_absent "$out" 'Password:'
printf fail > "$fixture/admin-mode"
out="$(reset_screen confirm)"
assert_contains "$out" "The admin command failed. See $prod/production.log."
# The instance menu offers and dispatches the action.
(
  lifecycle_status() { printf '%s\n' Healthy; }
  instance_action() { printf 'ACTION:%s\n' "$1"; }
  : > "$prod/installation.ready"
  out="$(printf 'password\nback\n' | manage_instance fluidweb-prod Production "$prod")"
  assert_contains "$out" 'ACTION:Reset password'
)
printf '%s\n' 'Reset password screen tests passed.'

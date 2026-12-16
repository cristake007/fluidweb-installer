#!/usr/bin/env bash
# Screen contracts: actual Bash menu functions and selector, fake infrastructure.
# Never touch Docker, Git remotes, sudo, Nginx or /opt/fluidweb.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT_DIR="$ROOT/scripts"
for file in "$ROOT/install.sh" "$SCRIPT_DIR/admin_menu.sh" "$SCRIPT_DIR"/menus/*.sh "$SCRIPT_DIR"/lib/*.sh; do
  bash -n "$file"
done
source "$SCRIPT_DIR/lib/log.sh"
source "$SCRIPT_DIR/lib/ui.sh"
source "$SCRIPT_DIR/lib/instance_config.sh"
source "$SCRIPT_DIR/lib/reinstall.sh"
for page in "$SCRIPT_DIR"/menus/*.sh; do source "$page"; done
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
UI_ALTERNATE=0
dev="$fixture/fluidweb-dev"
prod="$fixture/fluidweb-prod"
BACKUP_ROOT="$fixture/backups"
backup_id=20261216T200000Z-abcdefgh
mkdir -p "$BACKUP_ROOT/fluidweb-dev/$backup_id"
printf '%s\n' PURPOSE=manual > "$BACKUP_ROOT/fluidweb-dev/$backup_id/manifest.conf"
assert_contains() {
  [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n%s\n' "$2" "$1" >&2; exit 1; }
}
assert_absent() {
  [[ "$1" != *"$2"* ]] || { printf 'Unexpected output: %s\n%s\n' "$2" "$1" >&2; exit 1; }
}
screen_case() {
  local scenario="$1" input="$2"
  shift 2
  printf 'Testing: %s\n' "$scenario" >&2
  printf '%s' "$input" | "$@"
}
# Replace infrastructure boundaries only; UI navigation and input stay real.
instance_slot_path() {
  case "$1" in Development) printf '%s\n' "$dev";; Production) printf '%s\n' "$prod";; *) return 1;; esac
}
requirements_port() { [[ "$1" != "${BUSY_PORT:-0}" ]]; }
requirements_find_free_port() {
  local p="$1"
  while ! requirements_port "$p"; do p=$((p+1)); done
  printf '%s\n' "$p"
}
instance_public_ipv4() { printf '%s\n' 8.8.8.8; }
installation_prepare() { printf 'INSTALL_ARGS:%s|%s|%s|%s|%s\n' "$@"; }
select_docker_access() { return 0; }
run_installation_flow() ( "$@" )
requirements_collect_system() { printf 'Operating system\tOK\tFixture Linux\n'; }
requirements_collect_resources() { printf 'CPU\tOK\tFixture\n'; }
requirements_default_ports() { printf 'HTTP port 80\tFREE\tFixture\n'; }
requirements_collect_dependencies() { printf 'Docker CLI\tFOUND\tFixture\n'; }
lifecycle_status() { printf '%s\n' Healthy; }
lifecycle_change() { printf 'LIFECYCLE:%s|%s|%s|%s\n' "$1" "$2" "$3" "$4"; }
reinstall_check_runtime() { return 0; }
reinstall_check_resources() { printf '%s\n' present; }
uninstall_check_instance() { printf '%s\n' verified; }
uninstall_instance() { printf 'UNINSTALL_CALLED\n'; }
application_prepare() { printf 'APPLICATION_PREPARE_CALLED\n'; }
database_reinstall() { printf 'REINSTALL_CALLED\n'; }
orphan_preflight() { printf '%s\n' verified; }
orphan_reset() { printf 'ORPHAN_RESET_CALLED\n'; }
backup_storage() { printf '%s\n' "$BACKUP_ROOT/$1"; }
backup_bundle_path() {
  local path="$BACKUP_ROOT/$1/$2"
  [[ -d "$path" ]] || return 1
  printf '%s\n' "$path"
}
backup_create() { printf 'BACKUP_CREATE_CALLED\n'; }
backup_verify() { printf 'BACKUP_VERIFY:%s\n' "$4"; }
backup_restore() { printf 'BACKUP_RESTORE:%s\n' "$5"; }
backup_delete() { printf 'BACKUP_DELETE:%s\n' "$2"; }
logs_stream() { printf 'LOGS:%s|%s|%s\n' "$4" "$5" "$6"; }
lifecycle_verified_ids() { printf 'db||\n'; }
lifecycle_service_status() { printf '%s\n' Healthy; }
health_database_query() { return 0; }
application_source() { printf '%s/source\n' "$1"; }
update_revision() { printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n'; }
update_fetch() { printf 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\n'; }
update_scope() { printf 'metadata\n'; }
update_git() { if [[ "$2" == symbolic-ref ]]; then printf 'dev\n'; else printf 'CHANGE_FIXTURE\n'; fi; }
update_history_file() { printf '%s/update-history.tsv\n' "$1"; }
update_worktree_clean() { return 0; }
update_apply() { printf 'UPDATE_APPLY_CALLED\n'; }

out="$(screen_case 'Main menu / exit' $'back\n' main)"
for label in 'Installation & Administration' 'New installation' 'Manage installations' 'System requirements' Exit; do assert_contains "$out" "$label"; done
assert_absent "$out" 'UI PREVIEW'

out="$(screen_case 'Environment / back' $'back\n' new_installation_flow)"
assert_contains "$out" 'Development - editable sources'
assert_contains "$out" 'Production - versioned release'
assert_absent "$out" ' / Configuration'

printf -v input 'development\n%s\nlocal\n8090\ninstall\n' "$dev"
out="$(screen_case 'Development / editable runtime and port / review / install' "$input" new_installation_flow)"
for label in 'Runtime directory [' 'Local frontend upstream port [' 'Development / Review' 'http://127.0.0.1' '127.0.0.1:8090'; do assert_contains "$out" "$label"; done
assert_contains "$out" "INSTALL_ARGS:Development|fluidweb-dev|$dev|127.0.0.1|8090"

printf -v input 'development\n%s\npublic\n8091\nback\n' "$dev"
out="$(screen_case 'Development / public IPv4 / cancel' "$input" new_installation_flow)"
assert_contains "$out" 'Detected public IPv4: 8.8.8.8'
assert_contains "$out" 'http://8.8.8.8'
assert_absent "$out" INSTALL_ARGS

printf -v input 'production\n%s\napp.example.com\n8092\ninstall\n' "$prod"
out="$(screen_case 'Production / editable runtime, domain and port' "$input" new_installation_flow)"
assert_contains "$out" 'Production domain ['
assert_contains "$out" 'Local frontend upstream port ['
assert_contains "$out" 'https://app.example.com (TLS configuration pending)'
assert_contains "$out" "INSTALL_ARGS:Production|fluidweb-prod|$prod|app.example.com|8092"

printf -v input 'development\n%s\nlocal\n80\n\nlocal\n8093\nedit\n\nlocal\n8094\ninstall\n' "$dev"
out="$(screen_case 'Configuration / invalid port / edit / preserve path' "$input" new_installation_flow)"
assert_contains "$out" 'Enter an upstream port between 1024 and 65535.'
assert_contains "$out" "INSTALL_ARGS:Development|fluidweb-dev|$dev|127.0.0.1|8094"

printf -v input 'development\n%s\nlocal\n\nback\n' "$dev"
out="$(BUSY_PORT=8080 screen_case 'Configuration / occupied port fallback' "$input" new_installation_flow)"
assert_contains "$out" 'Local frontend upstream port [8081]'
assert_absent "$out" INSTALL_ARGS
out="$(screen_case 'Configuration / field back' $'development\n:back\n' new_installation_flow)"
assert_absent "$out" 'Development / Review'
assert_absent "$out" INSTALL_ARGS

out="$(screen_case 'Manage installations / missing slots' $'back\n' manage_installations)"
assert_contains "$out" 'Manage Installations'
assert_contains "$out" 'Runtime directory absent'
assert_contains "$out" 'Inspect / recover orphan Development'
mkdir "$dev" "$prod"
printf '%s\n' INSTANCE_NAME=fluidweb-dev COMPOSE_PROJECT_NAME=fluidweb-dev ENVIRONMENT=Development DOMAIN=127.0.0.1 > "$dev/instance.conf"
printf '%s\n' INSTANCE_NAME=fluidweb-prod COMPOSE_PROJECT_NAME=fluidweb-prod ENVIRONMENT=Production DOMAIN=app.example.com > "$prod/instance.conf"
out="$(screen_case 'Manage installations / configured / open / back' $'Development\nback\nback\n' manage_installations)"
assert_contains "$out" 'Development (fluidweb-dev)'
assert_contains "$out" 'Production (fluidweb-prod)'
assert_contains "$out" 'Manage FluidWeb'
for label in Start Stop Restart 'View logs' 'Health check' 'Backup & restore' Update 'Clean reinstall' Uninstall Back; do assert_contains "$out" "$label"; done
out="$(screen_case 'Start / Stop / Restart dispatch' $'start\nstop\nrestart\nback\n' manage_instance fluidweb-dev Development "$dev")"
for action in Start Stop Restart; do assert_contains "$out" "LIFECYCLE:$action|fluidweb-dev|$dev|Development"; done

out="$(screen_case 'View logs / installation and container modes' $'installation\nnginx\nback\ncontainer\nbackend\nrecent\nfrontend\nlive\nback\nback\n' instance_logs_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Installation logs'
assert_contains "$out" 'Container logs'
assert_contains "$out" 'LOGS:installation|nginx|recent'
assert_contains "$out" 'LOGS:container|backend|recent'
assert_contains "$out" 'LOGS:container|frontend|live'

out="$(screen_case 'Health check / production incomplete / refresh' $'refresh\nback\n' instance_health_action fluidweb-prod "$prod" Production)"
assert_contains "$out" 'Health check: INCOMPLETE'
assert_contains "$out" 'Authenticated SQL'
assert_contains "$out" 'Run checks again'
[[ "$(grep -c 'Health check: INCOMPLETE' <<< "$out")" == 2 ]]

out="$(screen_case 'Backup / list / create / verify / cancel restore and delete' "list"$'\ncreate\nconfirm\nverify\n'"$backup_id"$'\nrestore\n'"$backup_id"$'\nwrong\ndelete\n'"$backup_id"$'\nwrong\nback\n' instance_backup_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Backups: 1'
assert_contains "$out" BACKUP_CREATE_CALLED
assert_contains "$out" "BACKUP_VERIFY:$backup_id"
assert_contains "$out" 'Restore replaces the database'
assert_contains "$out" 'permanently deleted'
assert_absent "$out" BACKUP_RESTORE:
assert_absent "$out" BACKUP_DELETE:

out="$(screen_case 'Update / history / unchecked install / check / changes / cancel' $'history\ninstall\ncheck\nchanges\ninstall\nback\nback\n' instance_update_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'No accessible update history'
assert_contains "$out" 'Check for a supported available update first.'
assert_contains "$out" 'Update available'
assert_contains "$out" CHANGE_FIXTURE
assert_absent "$out" UPDATE_APPLY_CALLED
out="$(screen_case 'Update / production unavailable' '' instance_update_action fluidweb-prod "$prod" Production)"
assert_contains "$out" 'Production updates require a versioned application image'

out="$(screen_case 'Clean reinstall / wrong confirmation' $'wrong\n' clean_reinstall_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Clean reinstall canceled.'
assert_absent "$out" APPLICATION_PREPARE_CALLED
assert_absent "$out" REINSTALL_CALLED
out="$(screen_case 'Uninstall / wrong confirmation' $'instance\nwrong\n' uninstall_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Uninstall canceled.'
assert_absent "$out" UNINSTALL_CALLED
out="$(screen_case 'Orphan recovery / cancel' $'back\n' orphan_recovery_action)"
assert_contains "$out" 'Release orphan Development slot'
assert_absent "$out" ORPHAN_RESET_CALLED

out="$(screen_case 'System requirements / refresh' $'check\nback\n' show_requirements)"
for label in 'System Requirements' 'Operating system' CPU 'HTTP port 80' 'Docker CLI' 'Refresh checks'; do assert_contains "$out" "$label"; done
[[ "$(grep -c 'Fixture Linux' <<< "$out")" == 2 ]]

# Validate the actual terminal key decoder using byte sequences.
source "$ROOT/scripts/lib/ui.sh"
[[ "$(printf '\033[A' | ui_read_key)" == up ]]
[[ "$(printf '\033[B' | ui_read_key)" == down ]]
[[ "$(printf '\033OA' | ui_read_key)" == up ]]
[[ "$(printf '\033OB' | ui_read_key)" == down ]]
[[ "$(printf '\n' | ui_read_key)" == enter ]]
[[ "$(printf '\033' | ui_read_key)" == back ]]
[[ "$(printf '1' | ui_read_key)" == ignore ]]
# Exercise the interactive selector using actual escape bytes, without a TTY.
source "$ROOT/scripts/lib/log.sh"
selector_output() (
  UI_ALTERNATE=1
  menu_select picked first 'first|First option' 'second|Second option' 'back|Back'
  printf 'SELECTED:%s\n' "$picked"
)
out="$(printf '\033[A\n' | selector_output)"
assert_contains "$out" 'SELECTED:first'
printf -v expected_color '%b%b%s' "$YELLOW" "$UI_BOLD" '> First option'
assert_contains "$out" "$expected_color"
assert_absent "$out" 'Up/Down: Navigate'
out="$(printf '\033[B\033[B\033[B\n' | selector_output)"
assert_contains "$out" 'SELECTED:back'
out="$(printf '\033[B\033[A\033[A\n' | selector_output)"
assert_contains "$out" 'SELECTED:first'
out="$(printf '\033[B\n' | selector_output)"
assert_contains "$out" 'SELECTED:second'
# A blocked move or unrelated key must produce no additional redraw.
initial="$(printf '\n' | selector_output)"
blocked="$(printf '\033[A1\n' | selector_output)"
[[ "$initial" == "$blocked" ]]
at_end="$(printf '\033[B\033[B\n' | selector_output)"
past_end="$(printf '\033[B\033[B\033[B1\n' | selector_output)"
[[ "$at_end" == "$past_end" ]]
# A normal selection change updates two rows, never clears the menu.
out="$(printf '\033[B\n' | selector_output)"
printf -v clear_menu '\033[J'
printf -v clear_line '\033[2K'
assert_absent "$out" "$clear_menu"
assert_absent "$out" "$clear_line"
assert_contains "$out" 'SELECTED:second'
out="$(ui_screen 'New Installation / Environment')"
assert_contains "$out" 'FluidWeb Platform Manager'
assert_contains "$out" 'New Installation / Environment'
assert_absent "$out" 'Installation & Administration'
# Progress is independent of execution and refuses invalid transitions.
progress_output() (
  UI_ALTERNATE=0
  ui_progress_init 'Docker Engine' 'Database'
  if ui_progress_update 0 OK; then exit 1; fi
  ui_progress_update 0 RUNNING
  ui_progress_update 0 OK
  if ui_progress_update 0 RUNNING; then exit 1; fi
  ui_progress_update 1 RUNNING
  ui_progress_update 1 FAILED
  if ui_progress_update 1 OK; then exit 1; fi
  ui_progress_end
)
out="$(progress_output)"
assert_contains "$out" 'Docker Engine'
assert_contains "$out" '[ RUNNING ]'
assert_contains "$out" '[ OK ]'
assert_contains "$out" '[ FAILED ]'
printf '%s\n' 'Menu preview smoke tests passed.'

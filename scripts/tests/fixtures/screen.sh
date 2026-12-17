#!/usr/bin/env bash
# Screen contracts: actual Bash menu functions and selector, fake infrastructure.
# Never touch Docker, Git remotes, sudo, Nginx or /opt/fluidweb.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../../.." && pwd)"
SCRIPT_DIR="$ROOT/scripts"
for file in "$ROOT/install.sh" "$SCRIPT_DIR/admin_menu.sh" "$SCRIPT_DIR"/menus/*.sh "$SCRIPT_DIR"/lib/*.sh; do
  bash -n "$file"
done
source "$SCRIPT_DIR/lib/log.sh"
source "$SCRIPT_DIR/lib/ui.sh"
source "$SCRIPT_DIR/lib/progress.sh"
source "$SCRIPT_DIR/lib/instance_config.sh"
source "$SCRIPT_DIR/lib/reinstall.sh"
source "$SCRIPT_DIR/lib/production.sh"
source "$SCRIPT_DIR/lib/admin.sh"
source "$SCRIPT_DIR/lib/backup.sh"
source "$SCRIPT_DIR/lib/update.sh"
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
docker_access_detect() { printf '%s\n' direct; }
sudo_keepalive_start() { return 0; }
sudo_keepalive_stop() { return 0; }
requirements_collect_system() { printf 'Operating system\tINFO\tFixture Linux\n'; }
requirements_collect_resources() { printf 'CPU\tINFO\tFixture\n'; }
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
lifecycle_service_status() { if [[ -n "$1" ]]; then printf '%s\n' Healthy; else printf '%s\n' 'Not provisioned'; fi; }
health_database_query() { return 0; }
application_source() { printf '%s/source\n' "$1"; }
update_revision() { printf 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa\n'; }
update_fetch() { printf 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb\n'; }
update_scope() { printf 'metadata\n'; }
update_git() { if [[ "$2" == symbolic-ref ]]; then printf 'dev\n'; else printf 'CHANGE_FIXTURE\n'; fi; }
update_history_file() { printf '%s/update-history.tsv\n' "$1"; }
update_worktree_clean() { return 0; }
update_apply() { printf 'UPDATE_APPLY_CALLED\n'; }
# stdout of fluidweb-admin is only the generated password.
admin_account() { printf '%s\n' 'Fixture-Admin-Pass'; }


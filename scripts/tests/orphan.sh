#!/usr/bin/env bash
# Mocked recovery safety ordering; never touch a real runtime or Docker.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/lib/orphan.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
directory="$fixture/missing"
mkdir "$fixture/backups"
db=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
backend=bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb
frontend=cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc
fixture_ids="$db|$backend|$frontend"
commands="$fixture/commands"
: > "$commands"
orphan_preflight() { printf '%s\n' "$fixture_ids"; }
backup_storage() { printf '%s\n' "$fixture/backups"; }
orphan_nginx_snapshot() { return "${BAD_NGINX:-0}"; }
lifecycle_stop_service() { printf 'stop %s\n' "$1" >> "$commands"; }
docker_install_command() {
  shift
  printf '%s\n' "$*" >> "$commands"
  if [[ "$1" == exec ]]; then
    [[ "${BAD_DUMP:-0}" == 0 ]] || return 1
    printf 'fixture archive\n'
  fi
}
backup_verify_dump() { [[ -s "$2" && "${BAD_VERIFY:-0}" == 0 ]]; }
uninstall_remove_nginx() { printf 'nginx removed\n' >> "$commands"; }
database_check_project() { return 0; }
uninstall_no_host_mounts() { return 0; }
uninstall_no_other_container_mounts() { return 0; }
instance_trusted_runtime_parent() { return 0; }
instance_slot_unregister() { return 0; }
DOCKER_ACCESS=direct
if orphan_reset fluidweb-dev "$directory" "$ROOT" "$fixture_ids" wrong >/dev/null 2>&1; then exit 1; fi
[[ ! -s "$commands" ]]
for failure in BAD_NGINX BAD_DUMP BAD_VERIFY; do
  : > "$commands"
  if (export "$failure=1"; orphan_reset fluidweb-dev "$directory" "$ROOT" "$fixture_ids" fluidweb-dev) >/dev/null 2>&1; then exit 1; fi
  if grep -Eq 'container rm|volume rm|network rm|nginx removed' "$commands"; then exit 1; fi
done
: > "$commands"
orphan_reset fluidweb-dev "$directory" "$ROOT" "$fixture_ids" fluidweb-dev
grep -qx 'volume rm fluidweb-dev_db-data' "$commands"
grep -qx 'network rm fluidweb-dev_default' "$commands"
[[ "$(grep -c '^container rm ' "$commands")" == 3 ]]
printf '%s\n' 'Orphan recovery ordering tests passed.'

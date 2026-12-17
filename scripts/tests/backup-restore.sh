#!/usr/bin/env bash
# Restore replaces data without an extra backup and puts the previous data back
# on failure. PostgreSQL is simulated by one file per database.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/lib/backup.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
directory="$fixture/fluidweb-dev"
bundle="$fixture/bundle"
pg="$fixture/pg"
id=20261217T120000Z-abcdefgh
DOCKER_ACCESS=direct
assert_contains() { [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n%s\n' "$2" "$1" >&2; exit 1; }; }

backup_bundle_path() { printf '%s\n' "$bundle"; }
backup_verify_files() { return 0; }
backup_verify_dump() { return 0; }
backup_current_ids() { printf 'db|backend|frontend\n'; }
backup_restore_compatible() { return 0; }
backup_custom_ready() { return 0; }
backup_safe_tree() { return 0; }
backup_create_bundle() { echo 'unexpected backup' >> "$fixture/calls"; printf '%s\n' "$bundle"; }
lifecycle_container_state() { if [[ -e "$fixture/stopped-$1" ]]; then echo 'exited|'; else echo 'running|healthy'; fi; }
lifecycle_stop_service() { echo "stop $1" >> "$fixture/calls"; : > "$fixture/stopped-$1"; }
lifecycle_start_service() {
  echo "start $1" >> "$fixture/calls"
  rm -f -- "$fixture/stopped-$1"
  # The container runs, but the application rejects the restored data.
  [[ "$FAIL" != start || "$(cat "$pg/fluidweb")" == current ]]
}
health_database_query() {
  # Only the restored data fails; the previous data is readable again.
  [[ "$FAIL" != check && "$FAIL" != revert ]] || [[ "$(cat "$pg/fluidweb")" == current ]]
}
docker_install_command() {
  local last="${!#}" line
  case "$*" in
    *' createdb '*) : > "$pg/$last" ;;
    *' pg_restore '*) [[ "$FAIL" != load ]] || return 1; cat > "$pg/${last#--dbname=}" ;;
    *' dropdb '*) rm -- "$pg/$last" ;;
    *' psql '*)
      [[ -e "$fixture/stopped-backend" ]] || { echo 'Database is in use' >&2; return 1; }
      echo switch >> "$fixture/calls"
      if [[ "$FAIL" == switch || ( "$FAIL" == revert && "$(grep -c switch "$fixture/calls")" == 2 ) ]]; then return 1; fi
      while IFS= read -r line; do
        if [[ "$line" =~ ^ALTER\ DATABASE\ ([a-z0-9_]+)\ RENAME\ TO\ ([a-z0-9_]+)\;$ ]]; then
          mv -T -- "$pg/${BASH_REMATCH[1]}" "$pg/${BASH_REMATCH[2]}" || return 1
        fi
      done ;;
    *) echo "Unexpected Docker call: $*" >&2; return 1 ;;
  esac
}
run() {
  FAIL="$1"
  rm -rf -- "$directory" "$bundle" "$pg"
  mkdir -p "$directory/custom" "$bundle/custom" "$pg"
  echo current > "$pg/fluidweb"; echo current > "$directory/custom/file"
  echo restored > "$bundle/database.dump"; echo restored > "$bundle/custom/file"
  rm -f -- "$fixture"/stopped-*
  : > "$fixture/calls"
  rc=0
  out="$(backup_restore fluidweb-dev "$directory" Development "$ROOT" "$id" "$id" 2>&1)" || rc=$?
  if grep -q 'unexpected backup' "$fixture/calls"; then echo 'Restore created a backup' >&2; exit 1; fi
}
# The instance holds exactly one database and one custom tree, and runs again.
settled() {
  [[ "$(cat "$pg/fluidweb")" == "$1" && "$(cat "$directory/custom/file")" == "$1" ]]
  [[ "$(ls "$pg")" == fluidweb && "$(ls -A "$directory")" == custom ]]
  [[ "$(tail -n 2 "$fixture/calls")" == $'start backend\nstart frontend' ]]
}

run none;  [[ "$rc" == 0 ]]; settled restored
run load;  [[ "$rc" != 0 ]]; settled current; assert_contains "$out" 'The current data was not changed.'
run check; [[ "$rc" != 0 ]]; settled current; assert_contains "$out" 'The previous data was put back.'
run start; [[ "$rc" != 0 ]]; settled current; assert_contains "$out" 'The application did not start with the restored data.'
assert_contains "$out" 'The previous data was put back.'
# An uncertain switch or a failed return deletes nothing and starts nothing.
for failure in switch revert; do
  run "$failure"
  [[ "$rc" != 0 ]]
  assert_contains "$out" 'Application remains stopped. Nothing was deleted.'
  grep -qx current "$pg"/*; grep -qx restored "$pg"/*
  if grep -q '^start' "$fixture/calls"; then echo 'Application was started' >&2; exit 1; fi
done
# A wrong confirmation changes nothing.
run none; echo current > "$pg/fluidweb"; : > "$fixture/calls"
if backup_restore fluidweb-dev "$directory" Development "$ROOT" "$id" wrong; then exit 1; fi
[[ ! -s "$fixture/calls" && "$(cat "$pg/fluidweb")" == current ]]
printf '%s\n' 'Backup restore tests passed.'

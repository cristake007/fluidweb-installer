#!/usr/bin/env bash
# Restore replaces data without an extra backup, never changes the installed
# release and puts the previous data back on failure. PostgreSQL is simulated by
# one file per database.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
for lib in reinstall production update backup; do source "$ROOT/scripts/lib/$lib.sh"; done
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
backup_image_id() { printf '%s\n' "${DB_IMAGE:-postgres-image}"; }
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
  echo 'DATABASE_IMAGE=postgres-image' > "$bundle/manifest.conf"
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
# Another PostgreSQL image is refused before anything stops.
DB_IMAGE=other run none
[[ "$rc" != 0 && ! -s "$fixture/calls" ]]; assert_contains "$out" 'another PostgreSQL image'

# Production: data moves only forward and the installed release never changes.
image() { printf 'ghcr.io/cristake007/fluidweb:%s@sha256:%s\n' "$1" "$(printf "$2%.0s" {1..64})"; }
V1_2="$(image v1.2-alpha 2)"
directory="$fixture/fluidweb-prod"
backup_current_ids() { printf 'db|backend|\n'; }
run_production() {
  FAIL="$1"
  rm -rf -- "$directory" "$bundle" "$pg"; rm -f -- "$fixture"/stopped-*
  mkdir -p "$directory/custom" "$directory/secrets" "$bundle/custom" "$bundle/config/secrets" "$pg"
  # After a reinstall the passwords and settings differ; that must not matter.
  echo new > "$directory/secrets/database-password"; echo old > "$bundle/config/secrets/database-password"
  echo FRONTEND_PORT=8083 > "$directory/instance.conf"
  production_replace_image "$directory" "${3:-$V1_2}"
  echo current > "$pg/fluidweb"; echo current > "$directory/custom/file"
  echo restored > "$bundle/database.dump"; echo restored > "$bundle/custom/file"
  printf '%s\n' DATABASE_IMAGE=postgres-image "APPLICATION_RELEASE=$2" > "$bundle/manifest.conf"
  : > "$fixture/calls"
  rc=0
  out="$(backup_restore fluidweb-prod "$directory" Production "$ROOT" "$id" "$id" 2>&1)" || rc=$?
}
production_is() {
  [[ "$(cat "$pg/fluidweb")" == "$1" && "$(cat "$directory/custom/file")" == "$1" && "$(ls "$pg")" == fluidweb ]]
  [[ "$(production_saved_image "$directory")" == "${2:-$V1_2}" && "$(cat "$directory/secrets/database-password")" == new ]]
}
for release in "$V1_2" "$(image v1.1-alpha 1)" "$(image v0.9-alpha 1)" "$(image v1.2-alpha 3)"; do
  run_production none "$release"; [[ "$rc" == 0 ]]; production_is restored
  [[ "$(cat "$fixture/calls")" == $'stop backend\nswitch\nstart backend' ]]
done
# The installed release cannot use the older data: the previous data returns.
run_production start "$(image v1.1-alpha 1)"; [[ "$rc" != 0 ]]; production_is current
assert_contains "$out" 'The previous data was put back.'
# A newer backup is refused before anything stops. Versions compare as numbers.
for release in "$(image v1.3-alpha 1)" "$(image v1.10-alpha 1)" "$(image v2.0-alpha 1)"; do
  run_production none "$release"; [[ "$rc" != 0 && ! -s "$fixture/calls" ]]; production_is current
  assert_contains "$out" 'Install the update first'
done
run_production none "$V1_2" "$(image v1.10-alpha 4)"; [[ "$rc" == 0 ]]; production_is restored "$(image v1.10-alpha 4)"
# A backup without a valid or comparable release is refused.
for release in not-provisioned 'ghcr.io/other/app:v1@sha256:1' '' "$(image nightly 1)"; do
  run_production none "$release"; [[ "$rc" != 0 && ! -s "$fixture/calls" ]]; production_is current
done
printf '%s\n' 'Backup restore tests passed.'

#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/installer/lib/docker.sh"
source "$ROOT/installer/lib/requirements.sh"
source "$ROOT/installer/lib/instance_config.sh"
source "$ROOT/installer/lib/database.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
mkdir "$fixture/bin"
cp "$ROOT/installer/tests/fixtures/docker-stub.sh" "$fixture/bin/docker"
chmod +x "$fixture/bin/docker"
export PATH="$fixture/bin:$PATH"
requirements_port() { return 0; }
new_instance() {
  instance_prepare Development "$1" "$fixture/$1" fluidweb.localhost 8080 "$ROOT"
}
new_instance database-test
database_install database-test "$fixture/database-test" "$ROOT"
[[ "$(cat "$fixture/database-test/database.ready")" == DATABASE_STATE=ready ]]
[[ "$(stat -c %a "$fixture/database-test/database.log")" == 600 ]]
cmp "$ROOT/compose.yaml" "$fixture/database-test/compose.yaml"
grep -qx 'POSTGRES_IMAGE=postgres:18.7-trixie' "$fixture/database-test/.env"
[[ "$(stat -c %a "$fixture/database-test/.env")" == 600 ]]
for failure in collision startup role auth; do
  name="test-$failure"
  new_instance "$name"
  export FAKE_DB_FAILURE="$failure"
  if output="$(database_install "$name" "$fixture/$name" "$ROOT" 2>&1)"; then exit 1; fi
  [[ ! -e "$fixture/$name/database.ready" ]]
  password="$(cat "$fixture/$name/secrets/database-password")"
  [[ "$output" != *"$password"* ]]
  if [[ -f "$fixture/$name/database.log" ]]; then
    if grep -Fq "$password" "$fixture/$name/database.log"; then exit 1; fi
  fi
  if [[ "$failure" == collision ]]; then [[ ! -e "$fixture/$name/compose.yaml" ]]; fi
  unset FAKE_DB_FAILURE
done
# Never overwrite the Compose configuration or readiness marker on repeat.
if database_install database-test "$fixture/database-test" "$ROOT" 2>/dev/null; then exit 1; fi
[[ "$(cat "$fixture/database-test/database.ready")" == DATABASE_STATE=ready ]]
printf '%s\n' 'Database orchestration tests passed (Docker stub).'

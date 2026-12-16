#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/lib/docker.sh"
source "$ROOT/scripts/lib/requirements.sh"
source "$ROOT/scripts/lib/instance_config.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
mkdir "$fixture/repo"
# Deterministic listener fixture, no real binding or service operations.
requirements_port() { [[ "$1" != 8081 ]]; }
instance_prepare Development fluidweb-dev "$fixture/dev" fluidweb.localhost 8080 "$fixture/repo"
[[ "$(stat -c %a "$fixture/dev")" == 700 ]]
[[ "$(stat -c %a "$fixture/dev/secrets")" == 700 ]]
[[ "$(stat -c %a "$fixture/dev/instance.conf")" == 600 ]]
for file in "$fixture/dev/secrets/database-password" "$fixture/dev/secrets/postgres-admin-password" "$fixture/dev/secrets/app-secret"; do
  [[ "$(stat -c %a "$file")" == 600 ]]
  [[ "$(cat "$file")" =~ ^[0-9a-f]{64}$ ]]
done
[[ "$(cat "$fixture/dev/secrets/database-password")" != "$(cat "$fixture/dev/secrets/app-secret")" ]]
[[ "$(cat "$fixture/dev/secrets/database-password")" != "$(cat "$fixture/dev/secrets/postgres-admin-password")" ]]
grep -qx 'DATABASE_HOST=db' "$fixture/dev/instance.conf"
grep -qx 'DATABASE_USER=fluidweb' "$fixture/dev/instance.conf"
grep -qx 'STATE=prepared' "$fixture/dev/instance.conf"
grep -qx 'FRONTEND_HOST=127.0.0.1' "$fixture/dev/instance.conf"
before="$(cat "$fixture/dev/secrets/database-password")"
if instance_prepare Development fluidweb-dev "$fixture/dev" fluidweb.localhost 8080 "$fixture/repo" 2>/dev/null; then exit 1; fi
[[ "$before" == "$(cat "$fixture/dev/secrets/database-password")" ]]
for path in "$fixture/repo/instance" "$fixture/missing/instance" "$fixture/../unsafe"; do
  if instance_validate Development fluidweb-dev "$path" fluidweb.localhost 8080 "$fixture/repo" 2>/dev/null; then exit 1; fi
done
if instance_validate Development fluidweb-dev "$fixture/busy" fluidweb.localhost 8081 "$fixture/repo" 2>/dev/null; then exit 1; fi
ln -s "$fixture" "$fixture/link"
if instance_validate Development fluidweb-dev "$fixture/link/instance" fluidweb.localhost 8080 "$fixture/repo" 2>/dev/null; then exit 1; fi
mkdir -p "$fixture/other-git/.git"
if instance_validate Development fluidweb-dev "$fixture/other-git/instance" fluidweb.localhost 8080 "$fixture/repo" 2>/dev/null; then exit 1; fi
if instance_validate Development fluidweb-dev "$fixture/bad-port" fluidweb.localhost 80 "$fixture/repo" 2>/dev/null; then exit 1; fi
if valid_domain $'example.com\nINJECT=1'; then exit 1; fi
instance_prepare Production fluidweb-prod "$fixture/prod" APP.EXAMPLE.COM 8080 "$fixture/repo"
grep -qx 'DOMAIN=app.example.com' "$fixture/prod/instance.conf"
if instance_validate Development fluidweb-dev "$fixture/bad" https://bad.example 8080 "$fixture/repo" 2>/dev/null; then exit 1; fi
[[ ! -e "$fixture/busy" && ! -e "$fixture/bad-port" && ! -e "$fixture/bad" ]]
# An existing empty directory is valid; sibling instances do not block it.
mkdir -p "$fixture/runtime/empty" "$fixture/runtime/other-instance"
printf '%s\n' 'keep' > "$fixture/runtime/other-instance/data"
instance_validate Development fluidweb-empty "$fixture/runtime/empty" fluidweb.localhost 8080 "$fixture/repo"
instance_prepare Development fluidweb-empty "$fixture/runtime/empty" fluidweb.localhost 8080 "$fixture/repo"
[[ "$(stat -c %a "$fixture/runtime/empty")" == 700 ]]
[[ -f "$fixture/runtime/empty/instance.conf" ]]
[[ "$(cat "$fixture/runtime/other-instance/data")" == keep ]]
# Nonempty directories (including hidden files) are never adopted or modified.
mkdir "$fixture/nonempty" "$fixture/hidden" "$fixture/with-subdir"
printf '%s\n' 'keep' > "$fixture/nonempty/file"
printf '%s\n' 'keep' > "$fixture/hidden/.old-config"
mkdir "$fixture/with-subdir/child"
for path in "$fixture/nonempty" "$fixture/hidden" "$fixture/with-subdir"; do
  if error="$(instance_prepare Development fluidweb-dev "$path" fluidweb.localhost 8080 "$fixture/repo" 2>&1)"; then exit 1; fi
  [[ "$error" == *'Runtime directory is not empty:'* ]]
  [[ ! -e "$path/secrets" && ! -e "$path/instance.conf" ]]
done
[[ "$(cat "$fixture/nonempty/file")" == keep && "$(cat "$fixture/hidden/.old-config")" == keep ]]
ln -s "$fixture/runtime" "$fixture/runtime-link"
if instance_validate Development fluidweb-dev "$fixture/runtime-link" fluidweb.localhost 8080 "$fixture/repo" 2>/dev/null; then exit 1; fi
# The parent Git worktree protection still applies when the target is empty.
mkdir "$fixture/other-git/empty"
if error="$(instance_validate Development fluidweb-dev "$fixture/other-git/empty" fluidweb.localhost 8080 "$fixture/repo" 2>&1)"; then exit 1; fi
[[ "$error" == *"$fixture/other-git"* ]]
# Planning and direct preparation must not create files before Install.
instance_validate Development fluidweb-test "$fixture/planned" fluidweb.localhost 8080 "$fixture/repo" plan
[[ ! -e "$fixture/planned" ]]
instance_prepare_runtime_path Development fluidweb-test "$fixture/planned" fluidweb.localhost 8080 "$fixture/repo" none
[[ ! -e "$fixture/planned" ]]
# Exercise the sudo orchestration with stubs, never using real sudo in the suite.
(
  instance_validate() { return 0; }
  instance_runtime_plan() { printf '%s\n' sudo; }
  instance_trusted_runtime_parent() { return 0; }
  sudo() { printf '%s\n' "$*" >> "$fixture/sudo.calls"; }
  if instance_prepare_runtime_path Development fluidweb-test /opt/fluidweb/fluidweb-test fluidweb.localhost 8080 "$fixture/repo" none 2>/dev/null; then exit 1; fi
  [[ ! -e "$fixture/sudo.calls" ]]
  instance_prepare_runtime_path Development fluidweb-test /opt/fluidweb/fluidweb-test fluidweb.localhost 8080 "$fixture/repo" sudo
  grep -Fxq -- '-- mkdir -m 700 -- /opt/fluidweb/fluidweb-test' "$fixture/sudo.calls"
  grep -Fxq -- "-- chown --no-dereference -- $EUID:$(id -g) /opt/fluidweb/fluidweb-test" "$fixture/sudo.calls"
  if grep -Fxq -- "-- chown --no-dereference -- $EUID:$(id -g) /opt/fluidweb" "$fixture/sudo.calls"; then exit 1; fi
  : > "$fixture/sudo.calls"
  sudo() { printf '%s\n' "$*" >> "$fixture/sudo.calls"; return 1; }
  if instance_prepare_runtime_path Development fluidweb-test /opt/fluidweb/fluidweb-test fluidweb.localhost 8080 "$fixture/repo" sudo 2>/dev/null; then exit 1; fi
  if grep -q chown "$fixture/sudo.calls"; then exit 1; fi
)

# Reserved environment defaults and normalized runtime locations.
instance_slot_candidate Development fluidweb-dev /srv/fluidweb-dev
instance_slot_candidate Production fluidweb-prod /srv/apps/fluidweb-prod
for path in /srv/wrong /srv/../fluidweb-dev /srv//fluidweb-dev /opt/fluidweb/backups/fluidweb-dev; do
  if instance_slot_candidate Development fluidweb-dev "$path" >/dev/null 2>&1; then exit 1; fi
done
if instance_slot_candidate Production fluidweb-dev /srv/fluidweb-dev >/dev/null 2>&1; then exit 1; fi

# Exercise the real record parser, reservation lock and release against a private
# registry. Only the privileged boundary and root ownership lookup are fixtures.
(
  registry="$fixture/registry"
  mkdir -p "$fixture/instances"
  instance_slot_file() { printf '%s/.%s.path\n' "$registry" "$(instance_slot_name "$1")"; }
  instance_trusted_runtime_parent() { return 0; }
  host_dependencies_root() { "$@"; }
  stat() {
    if [[ "$1" == -c && "$2" == '%u:%a:%h' ]]; then
      command stat -c '0:%a:%h' "$3"
    else command stat "$@"; fi
  }
  runtime="$fixture/instances/team-dev"
  instance_slot_register Development team-dev "$runtime"
  [[ "$(cat "$registry/.fluidweb-dev.path")" == "$runtime" ]]
  instance_prepare Development team-dev "$runtime" 127.0.0.1 8090 "$fixture/repo"
  grep -Fxq INSTANCE_NAME=team-dev "$runtime/instance.conf"
  grep -Fxq COMPOSE_PROJECT_NAME=team-dev "$runtime/instance.conf"
  instance_slot_validate Development team-dev "$runtime"
  source "$ROOT/scripts/lib/reinstall.sh"
  source "$ROOT/scripts/lib/nginx.sh"
  printf '%s\n' FLUIDWEB_BACKEND_PORT=9080 > "$runtime/backend.env"
  nginx_render team-dev "$runtime" "$ROOT" > "$fixture/nginx.conf"
  grep -Fxq '# Managed FluidWeb Development instance: team-dev' "$fixture/nginx.conf"
  grep -Fq 'proxy_pass http://127.0.0.1:8090;' "$fixture/nginx.conf"
  if instance_slot_register Production team-dev "$fixture/team-dev"; then exit 1; fi
  if instance_slot_register Development different "$fixture/different"; then exit 1; fi
  if instance_slot_unregister Development team-dev "$runtime"; then exit 1; fi
  mv "$runtime" "$fixture/quarantined"
  instance_slot_unregister Development team-dev "$runtime"
  [[ ! -e "$registry/.fluidweb-dev.path" ]]

  # Both legacy forms continue to resolve without migration.
  [[ "$(instance_slot_path Development)" == "$registry/fluidweb-dev" ]]
  legacy="$fixture/instances/fluidweb-prod"
  printf '%s\n' "$legacy" > "$registry/.fluidweb-prod.path"
  chmod 644 "$registry/.fluidweb-prod.path"
  instance_slot_validate Production fluidweb-prod "$legacy"
)
printf '%s\n' 'Instance configuration tests passed.'

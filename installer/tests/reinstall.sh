#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/installer/lib/docker.sh"
source "$ROOT/installer/lib/requirements.sh"
source "$ROOT/installer/lib/instance_config.sh"
source "$ROOT/installer/lib/database.sh"
source "$ROOT/installer/lib/reinstall.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
mkdir "$fixture/bin"
cp "$ROOT/installer/tests/fixtures/docker-stub.sh" "$fixture/bin/docker"
chmod +x "$fixture/bin/docker"
export PATH="$fixture/bin:$PATH"
requirements_port() { return 0; }
name=fluidweb-test
runtime="$fixture/$name"
instance_prepare Development "$name" "$runtime" fluidweb.localhost 8080 "$ROOT"
database_install "$name" "$runtime" "$ROOT"
[[ "$(instance_discover "$fixture")" == "$name"$'\t'Development ]]
config_before="$(sha256sum "$runtime/instance.conf")"
secret_before="$(sha256sum "$runtime/secrets/"*)"
printf '%s\n' keep > "$runtime/source-placeholder"
# Mock real Docker ownership checks with deterministic resource identities.
container_id=aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa
state_file="$fixture/state"
printf '%s\n' present > "$state_file"
log_file="$fixture/commands"
docker_install_command() {
  shift
  printf '%s\n' "$*" >> "$log_file"
  if [[ "$(cat "$state_file")" == present ]]; then
    case "$1 $2" in
      'ps -a')
        if [[ "$*" == *'--format {{.ID}}'* ]]; then printf '%s\n' "$container_id"; else printf '%s\n' "$name-db-1"; fi ;;
      'container inspect')
        case "$3 $4" in
          *Config.Labels*) printf '%s\n' "$name|db|${FOREIGN_DIRECTORY:-$runtime}|$runtime/compose.yaml" ;;
          *Mounts*) printf '%s\n' "${name}_db-data" ;;
          *NetworkSettings.Networks*) printf '%s\n' "${name}_default" ;;
          *) return 1 ;;
        esac ;;
      'volume ls') printf '%s\n' "${name}_db-data" ;;
      'network ls') printf '%s\n' "${name}_default" ;;
      'volume inspect') printf '%s\n' "$name|db-data" ;;
      'network inspect')
        if [[ "$4" == *Containers* ]]; then printf '%s\n' "${FOREIGN_ENDPOINT:-$container_id}"; else printf '%s\n' "$name|default"; fi ;;
      'compose --project-name')
        [[ "$*" == *'down --volumes' ]] || return 1
        printf '%s\n' absent > "$state_file" ;;
      *) return 1 ;;
    esac
  else
    if [[ "$*" == *'down --volumes'* ]]; then return 1; fi
    "$fixture/bin/docker" --host unix:///var/run/docker.sock "$@"
  fi
}
[[ "$(reinstall_check_resources "$name" "$runtime")" == present ]]
if database_reinstall "$name" "$runtime" "$ROOT" wrong 2>/dev/null; then exit 1; fi
if FOREIGN_DIRECTORY=/foreign database_reinstall "$name" "$runtime" "$ROOT" "$name" 2>/dev/null; then exit 1; fi
if FOREIGN_ENDPOINT=foreign database_reinstall "$name" "$runtime" "$ROOT" "$name" 2>/dev/null; then exit 1; fi
[[ "$(cat "$state_file")" == present ]]
if grep -q 'down --volumes' "$log_file"; then exit 1; fi
# Production must never be accepted, even when other metadata is correct.
instance_prepare Production fluidweb-prod "$fixture/fluidweb-prod" app.example.com 8080 "$ROOT"
if reinstall_check_runtime fluidweb-prod "$fixture/fluidweb-prod" "$ROOT"; then exit 1; fi
# The approved reset removes only the verified project; then reuses normal install.
database_reinstall "$name" "$runtime" "$ROOT" "$name"
[[ "$(cat "$state_file")" == absent ]]
[[ "$(grep -c 'down --volumes' "$log_file")" == 1 ]]
[[ "$(cat "$runtime/database.ready")" == DATABASE_STATE=ready ]]
[[ "$(sha256sum "$runtime/instance.conf")" == "$config_before" ]]
[[ "$(sha256sum "$runtime/secrets/"*)" == "$secret_before" ]]
[[ "$(cat "$runtime/source-placeholder")" == keep ]]
# If all resources are absent, retry through the same safe path.
database_reinstall "$name" "$runtime" "$ROOT" "$name"
[[ "$(grep -c 'down --volumes' "$log_file")" == 1 ]]
# Reject modified runtime compose and symlinks before cleanup.
printf '\n# changed\n' >> "$runtime/compose.yaml"
if database_reinstall "$name" "$runtime" "$ROOT" "$name" 2>/dev/null; then exit 1; fi
cmp -s "$ROOT/compose.yaml" "$runtime/compose.yaml" && exit 1
printf '%s\n' 'Clean reinstall tests passed (Docker stub).'

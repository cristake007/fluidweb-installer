#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/installer/lib/docker.sh"
source "$ROOT/installer/lib/requirements.sh"
assert_contains() {
  [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n' "$2" >&2; exit 1; }
}
system_report="$(requirements_collect_system)"
resource_report="$(requirements_collect_resources)"
port_report="$(requirements_default_ports)"
dependency_report="$(requirements_collect_dependencies)"
for label in 'Operating system' Kernel Architecture Bash Privileges; do
  assert_contains "$system_report" "$label"$'\t'
done
for label in CPU Memory 'Disk space' 'Runtime path access'; do
  assert_contains "$resource_report" "$label"$'\t'
done
for label in 'HTTP port 80' 'HTTPS port 443' 'Dev upstream 8080' 'Prod upstream 8081'; do
  assert_contains "$port_report" "$label"$'\t'
done
for label in 'Docker CLI' 'Docker Compose' 'Nginx (host)' 'Docker daemon'; do
  assert_contains "$dependency_report" "$label"$'\t'
done
[[ "$system_report" != *$'CPU\t'* && "$system_report" != *$'HTTP port 80\t'* ]]
[[ "$resource_report" != *$'Operating system\t'* && "$resource_report" != *$'HTTP port 80\t'* ]]
[[ "$port_report" != *$'CPU\t'* && "$port_report" != *$'Docker CLI\t'* ]]
[[ "$dependency_report" != *$'Operating system\t'* ]]
# Version checks: isolated fake commands, not real services.
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
printf '#!/usr/bin/env bash\nprintf "Test version 1.2.3\\n"\n' > "$fixture/found"
printf '#!/usr/bin/env bash\nexit 1\n' > "$fixture/failing"
printf '#!/usr/bin/env bash\nexit 0\n' > "$fixture/empty"
chmod +x "$fixture/found" "$fixture/failing" "$fixture/empty"
assert_contains "$(requirements_tool Test "$fixture/found" --version)" $'Test\tFOUND\tTest version 1.2.3'
assert_contains "$(requirements_tool Test "$fixture/missing" --version)" $'Test\tMISSING\t'
assert_contains "$(requirements_tool Test "$fixture/failing" --version)" $'Test\tUNKNOWN\t'
assert_contains "$(requirements_tool Test "$fixture/empty" --version)" $'Test\tUNKNOWN\t'
assert_contains "$(requirements_emit Test INFO $'one\033two\nthree\tfour')" $'Test\tINFO\tone two three four'
assert_contains "$(requirements_disk "$fixture/missing")" $'Disk space\tUNKNOWN\t'
# Local port and Docker probe classifications without privileged operations.
mkdir "$fixture/bin"
cat > "$fixture/bin/ss" <<'STUB'
#!/usr/bin/env bash
case "$*" in
  *":80"|*":8081") printf '%s\n' 'LISTEN 0 128 127.0.0.1:8081 0.0.0.0:*' ;;
esac
STUB
cat > "$fixture/bin/docker" <<'STUB'
#!/usr/bin/env bash
case "${FAKE_DOCKER_RESULT:-ok}" in
  ok) printf '%s\n' '29.1.0' ;;
  denied) printf '%s\n' 'permission denied' >&2; exit 1 ;;
  failed) printf '%s\n' 'cannot connect to daemon' >&2; exit 1 ;;
esac
STUB
chmod +x "$fixture/bin/ss" "$fixture/bin/docker"
export PATH="$fixture/bin:$PATH"
ports="$(requirements_default_ports)"
assert_contains "$ports" $'HTTP port 80\tLISTENING\t'
assert_contains "$ports" $'HTTPS port 443\tFREE\t'
assert_contains "$ports" $'Dev upstream 8080\tFREE\t'
assert_contains "$ports" $'Prod upstream 8081\tBUSY\t'
[[ "$(requirements_find_free_port 8080)" == 8080 ]]
[[ "$(requirements_find_free_port 8081)" == 8082 ]]
if requirements_find_free_port 80; then exit 1; fi
# Failure to inspect ports is not treated as availability.
(
  requirements_port() { return 2; }
  rc=0
  requirements_find_free_port 8080 || rc=$?
  [[ "$rc" == 2 ]]
)
# An exhausted search has a defined limit and does not fabricate a port.
(
  requirements_port() { return 1; }
  rc=0
  requirements_find_free_port 8080 || rc=$?
  [[ "$rc" == 1 ]]
)
docker_access_probe direct
docker_compose_probe direct
export FAKE_DOCKER_RESULT=denied
rc=0
docker_access_probe direct || rc=$?
[[ "$rc" == 2 ]]
export FAKE_DOCKER_RESULT=failed
rc=0
docker_access_probe direct || rc=$?
# If a real local socket exists but is inaccessible, DENIED is also valid.
[[ "$rc" == 1 || "$rc" == 2 ]]
if docker_compose_probe direct; then exit 1; fi
printf '%s\n' 'System requirements tests passed.'

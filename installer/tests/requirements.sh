#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/installer/lib/requirements.sh"
assert_contains() {
  [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n' "$2" >&2; exit 1; }
}
system_report="$(requirements_collect_system)"
dependency_report="$(requirements_collect_dependencies)"
for label in 'Operating system' Kernel Architecture CPU Memory 'Disk space' \
  'Runtime path access' Bash Privileges 'Network and ports'; do
  assert_contains "$system_report" "$label"$'\t'
done
for label in 'Docker CLI' 'Docker Compose' 'Nginx (host)' 'Docker daemon'; do
  assert_contains "$dependency_report" "$label"$'\t'
done
assert_contains "$system_report" $'Network and ports\tPENDING\t'
assert_contains "$dependency_report" $'Docker daemon\tPENDING\t'
[[ "$system_report" != *$'Docker CLI\t'* ]]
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
printf '%s\n' 'System requirements tests passed.'

#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
for file in install.sh installer/admin_menu.sh installer/lib/platform_ui.sh installer/lib/ui.sh installer/lib/log.sh; do
  bash -n "$ROOT/$file"
done
assert_contains() {
  [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n' "$2" >&2; exit 1; }
}
run_menu() { printf '%s' "$1" | bash "$ROOT/install.sh" --plain; }
out="$(run_menu $'0\n')"
assert_contains "$out" 'MAIN MENU'
assert_contains "$out" 'No system changes'
out="$(run_menu $'1\n1\n\n\n\n\n1\n1\n0\n')"
assert_contains "$out" 'Development / Review'
assert_contains "$out" 'No commands were run'
out="$(run_menu $'1\n2\n\n\n\n\n0\n0\n')"
assert_contains "$out" 'Production / Review'
out="$(run_menu $'2\n1\n10\n1\n11\n0\n0\n0\n0\n')"
assert_contains "$out" 'Clean reinstall'
assert_contains "$out" 'No commands were run'
assert_contains "$out" 'Uninstall'
out="$(run_menu $'3\n1\n4\n1\n0\n')"
assert_contains "$out" 'SYSTEM REQUIREMENTS'
assert_contains "$out" 'DIAGNOSTICS'
out="$(run_menu $'9\n0\n')"
assert_contains "$out" 'Invalid option'
out="$(run_menu '')"
assert_contains "$out" 'MAIN MENU'
printf '%s\n' 'Menu preview smoke tests passed.'

#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
for file in install.sh installer/admin_menu.sh installer/lib/platform_ui.sh installer/lib/ui.sh installer/lib/log.sh; do
  bash -n "$ROOT/$file"
done
assert_contains() {
  [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n' "$2" >&2; exit 1; }
}
assert_absent() {
  [[ "$1" != *"$2"* ]] || { printf 'Unexpected output: %s\n' "$2" >&2; exit 1; }
}
run_menu() { printf '%s' "$1" | bash "$ROOT/install.sh" --plain; }
out="$(run_menu $'0\n')"
assert_contains "$out" 'MAIN MENU'
assert_contains "$out" 'No system changes'
out="$(run_menu $'1\n1\n\n\n\n\n1\n0\n')"
assert_contains "$out" 'Development / Review'
assert_contains "$out" 'http://fluidweb.localhost'
assert_contains "$out" '127.0.0.1:8080'
assert_contains "$out" '1) Install'
assert_contains "$out" 'Installation selected.'
assert_contains "$out" 'No commands were run'
assert_absent "$out" 'INSTALLATION / Confirmation'
out="$(run_menu $'1\n2\n\n\napp.example.com\n\n1\n0\n')"
assert_contains "$out" 'Production / Review'
assert_contains "$out" 'https://app.example.com (TLS configuration pending)'
assert_contains "$out" '127.0.0.1:8081'
assert_contains "$out" 'Installation selected.'
assert_absent "$out" 'INSTALLATION / Confirmation'
out="$(run_menu $'1\n1\n\n\nhttps://bad.example\n\n\ncustom.localhost\n8090\n2\n\n\n\n\n0\n0\n')"
assert_contains "$out" 'Enter a domain such as'
assert_contains "$out" 'http://custom.localhost'
assert_contains "$out" '127.0.0.1:8090'
out="$(run_menu $'2\n1\n9\n1\n10\n0\n0\n0\n0\n')"
assert_contains "$out" '9) Clean reinstall'
assert_contains "$out" 'No commands were run'
assert_contains "$out" '10) Uninstall'
assert_absent "$out" 'Repair installation'
out="$(run_menu $'3\n1\n4\n1\n0\n')"
assert_contains "$out" 'SYSTEM REQUIREMENTS'
assert_contains "$out" 'Nginx (host)'
assert_contains "$out" 'DIAGNOSTICS'
out="$(run_menu $'9\n0\n')"
assert_contains "$out" 'Invalid option'
out="$(run_menu '')"
assert_contains "$out" 'MAIN MENU'
printf '%s\n' 'Menu preview smoke tests passed.'

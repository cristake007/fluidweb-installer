#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
# Check every sourced installer script, including newly added pages/libraries.
for file in "$ROOT/install.sh" "$ROOT/installer/admin_menu.sh" "$ROOT"/installer/menus/*.sh "$ROOT"/installer/lib/*.sh; do
  bash -n "$file"
done
assert_contains() {
  [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n' "$2" >&2; exit 1; }
}
assert_absent() {
  [[ "$1" != *"$2"* ]] || { printf 'Unexpected output: %s\n' "$2" >&2; exit 1; }
}
run_menu() { printf '%s' "$1" | bash "$ROOT/install.sh" --plain; }
out="$(run_menu $'back\n')"
assert_contains "$out" 'Installation & Administration'
assert_absent "$out" 'UI PREVIEW'
assert_absent "$out" '1) New installation'
assert_absent "$out" 'Up/Down: Navigate'
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
mkdir "$fixture/bin"
cp "$ROOT/installer/tests/fixtures/docker-stub.sh" "$fixture/bin/docker"
cat > "$fixture/bin/ss" <<'STUB'
#!/usr/bin/env bash
# The last argument is the ss filter, e.g. sport = :8080.
port="${*: -1}"
port="${port##*:}"
if [[ ":${FAKE_BUSY_PORTS:-}:" == *":$port:"* ]]; then
  printf '%s\n' 'LISTEN 0 128 127.0.0.1:8080 0.0.0.0:*'
fi
STUB
cat > "$fixture/bin/nginx" <<'STUB'
#!/usr/bin/env bash
[[ "$1" == -v ]] && printf '%s\n' 'nginx version: nginx/1.26.3' >&2
STUB
chmod +x "$fixture/bin/docker" "$fixture/bin/ss" "$fixture/bin/nginx"
export PATH="$fixture/bin:$PATH"
# Java backend provisioning uses a disposable workspace, never the real repository.
mkdir -p "$fixture/repository/backend" "$fixture/repository/docker/backend"
cp "$ROOT/install.sh" "$ROOT/compose.yaml" "$fixture/repository/"
cp -a "$ROOT/installer" "$fixture/repository/"
cp -a "$ROOT/backend/pom.xml" "$ROOT/backend/src" "$fixture/repository/backend/"
cp "$ROOT/docker/backend/Dockerfile" "$ROOT/docker/backend/entrypoint.sh" "$fixture/repository/docker/backend/"
ROOT="$fixture/repository"
export FAKE_BACKEND_SOURCE="$ROOT/backend"
printf -v input 'new\ndevelopment\n\n%s\n\n\ninstall\nback\n' "$fixture/dev"
out="$(run_menu "$input")"
assert_contains "$out" 'Development / Review'
assert_contains "$out" 'Java / Open Liberty'
assert_contains "$out" 'http://fluidweb.localhost'
assert_contains "$out" '127.0.0.1:8080'
assert_contains "$out" 'PostgreSQL and Development backend are ready.'
assert_contains "$out" 'Frontend and Nginx are not installed yet. Application schema is not initialized.'
[[ "$(cat "$fixture/dev/backend.ready")" == BACKEND_STATE=ready ]]
grep -qx "FLUIDWEB_BACKEND_UID=$([[ $(id -u) == 0 ]] && echo 10001 || id -u)" "$fixture/dev/backend.env"
grep -qx 'FLUIDWEB_BACKEND_PORT=9080' "$fixture/dev/backend.env"
[[ -f "$fixture/dev/instance.conf" && -f "$fixture/dev/secrets/database-password" && -f "$fixture/dev/database.ready" ]]
assert_absent "$out" 'Installation preview completed.'
printf -v input 'new\nproduction\n\n%s\napp.example.com\n\ninstall\nback\n' "$fixture/prod"
out="$(run_menu "$input")"
assert_contains "$out" 'Production / Review'
assert_contains "$out" 'https://app.example.com (TLS configuration pending)'
assert_contains "$out" '127.0.0.1:8081'
assert_contains "$out" 'PostgreSQL 18.7 is ready.'
[[ -f "$fixture/prod/instance.conf" && -f "$fixture/prod/database.ready" ]]
export FAKE_BUSY_PORTS=8080:8081
printf -v input 'new\ndevelopment\n\n%s\n\n\ninstall\nback\n' "$fixture/dev-fallback"
out="$(run_menu "$input")"
assert_contains "$out" 'Local frontend upstream port [8082]'
assert_contains "$out" 'PostgreSQL and Development backend are ready.'
grep -qx 'FRONTEND_PORT=8082' "$fixture/dev-fallback/instance.conf"
printf -v input 'new\nproduction\n\n%s\napp.example.com\n\ninstall\nback\n' "$fixture/prod-fallback"
out="$(run_menu "$input")"
assert_contains "$out" 'Local frontend upstream port [8082]'
assert_contains "$out" 'PostgreSQL 18.7 is ready.'
grep -qx 'FRONTEND_PORT=8082' "$fixture/prod-fallback/instance.conf"
unset FAKE_BUSY_PORTS
printf -v input 'new\ndevelopment\n\n%s\nhttps://bad.example\n\n\ncustom.localhost\n8090\nedit\n\n\n\n\nback\nback\n' "$fixture/edited"
out="$(run_menu "$input")"
assert_contains "$out" 'Enter a domain such as'
assert_contains "$out" 'http://custom.localhost'
assert_contains "$out" '127.0.0.1:8090'
out="$(run_menu $'new\ndevelopment\n:back\nback\n')"
assert_absent "$out" 'Development / Review'
# Custom paths are accepted only when their basename matches the saved identity.
printf -v input 'new\ndevelopment\nfluidweb-test\n%s\n\n\ninstall\nback\n' "$fixture/fluidweb-test"
out="$(run_menu "$input")"
assert_contains "$out" 'PostgreSQL and Development backend are ready.'
printf -v input 'manage\ncustom\n%s\nreinstall\nwrong-name\nuninstall\nback\nback\nback\nback\n' "$fixture/fluidweb-test"
out="$(run_menu "$input")"
assert_contains "$out" 'Clean reinstall canceled.'
assert_contains "$out" 'Uninstall' 
assert_absent "$out" 'Repair installation'
out="$(run_menu $'requirements\ncheck\nback\ndiagnostics\ncheck\nback\n')"
assert_contains "$out" 'System Requirements'
assert_contains "$out" 'Nginx (host)'
assert_contains "$out" 'Host Dependencies'
# Sections must be in order and each row must belong to its own section.
[[ "$out" == *$'\nSystem\n\n'*'Operating system'*'Architecture'*$'\nResources\n\n'*'CPU'*'Runtime path access'*$'\nNetwork & Ports\n\n'*'HTTP port 80'*'Prod upstream 8081'*$'\nHost Dependencies\n\n'*'Docker CLI'*'Docker daemon'* ]]
assert_absent "$out" 'HOST INVENTORY | Read-only checks'
assert_absent "$out" 'No packages were installed, no sudo requested'
assert_absent "$out" 'Inventory only.'
assert_absent "$out" 'Bash                    ['
assert_absent "$out" 'Privileges              ['
assert_contains "$out" 'Operating system'
assert_contains "$out" 'Diagnostics'
out="$(run_menu $'1\nback\n')"
assert_contains "$out" 'Invalid action'
out="$(run_menu '')"
assert_contains "$out" 'Installation & Administration'
# Validate the actual terminal key decoder using byte sequences.
source "$ROOT/installer/lib/ui.sh"
[[ "$(printf '\033[A' | ui_read_key)" == up ]]
[[ "$(printf '\033[B' | ui_read_key)" == down ]]
[[ "$(printf '\033OA' | ui_read_key)" == up ]]
[[ "$(printf '\033OB' | ui_read_key)" == down ]]
[[ "$(printf '\n' | ui_read_key)" == enter ]]
[[ "$(printf '\033' | ui_read_key)" == back ]]
[[ "$(printf '1' | ui_read_key)" == ignore ]]
# Exercise the interactive selector using actual escape bytes, without a TTY.
source "$ROOT/installer/lib/log.sh"
selector_output() (
  UI_ALTERNATE=1
  menu_select picked first 'first|First option' 'second|Second option' 'back|Back'
  printf 'SELECTED:%s\n' "$picked"
)
out="$(printf '\033[A\n' | selector_output)"
assert_contains "$out" 'SELECTED:first'
printf -v expected_color '%b%b%s' "$YELLOW" "$UI_BOLD" '> First option'
assert_contains "$out" "$expected_color"
assert_absent "$out" 'Up/Down: Navigate'
out="$(printf '\033[B\033[B\033[B\n' | selector_output)"
assert_contains "$out" 'SELECTED:back'
out="$(printf '\033[B\033[A\033[A\n' | selector_output)"
assert_contains "$out" 'SELECTED:first'
out="$(printf '\033[B\n' | selector_output)"
assert_contains "$out" 'SELECTED:second'
# A blocked move or unrelated key must produce no additional redraw.
initial="$(printf '\n' | selector_output)"
blocked="$(printf '\033[A1\n' | selector_output)"
[[ "$initial" == "$blocked" ]]
at_end="$(printf '\033[B\033[B\n' | selector_output)"
past_end="$(printf '\033[B\033[B\033[B1\n' | selector_output)"
[[ "$at_end" == "$past_end" ]]
# A normal selection change updates two rows, never clears the menu.
out="$(printf '\033[B\n' | selector_output)"
printf -v clear_menu '\033[J'
printf -v clear_line '\033[2K'
assert_absent "$out" "$clear_menu"
assert_absent "$out" "$clear_line"
assert_contains "$out" 'SELECTED:second'
out="$(ui_screen 'New Installation / Environment')"
assert_contains "$out" 'FluidWeb Platform Manager'
assert_contains "$out" 'New Installation / Environment'
assert_absent "$out" 'Installation & Administration'
# Progress is independent of execution and refuses invalid transitions.
progress_output() (
  UI_ALTERNATE=0
  ui_progress_init 'Docker Engine' 'Database'
  if ui_progress_update 0 OK; then exit 1; fi
  ui_progress_update 0 RUNNING
  ui_progress_update 0 OK
  if ui_progress_update 0 RUNNING; then exit 1; fi
  ui_progress_update 1 RUNNING
  ui_progress_update 1 FAILED
  if ui_progress_update 1 OK; then exit 1; fi
  ui_progress_end
)
out="$(progress_output)"
assert_contains "$out" 'Docker Engine'
assert_contains "$out" '[ RUNNING ]'
assert_contains "$out" '[ OK ]'
assert_contains "$out" '[ FAILED ]'
printf '%s\n' 'Menu preview smoke tests passed.'

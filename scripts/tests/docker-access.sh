#!/usr/bin/env bash
# Docker access states, their messages, and the sudo keepalive lifetime.
# Docker and sudo are fixtures; real sudo is never called.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT_DIR="$ROOT/scripts"
for lib in log ui docker lifecycle; do source "$SCRIPT_DIR/lib/$lib.sh"; done
source "$SCRIPT_DIR/menus/installation.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
UI_ALTERNATE=0
assert_contains() { [[ "$1" == *"$2"* ]] || { printf 'Missing output: %s\n%s\n' "$2" "$1" >&2; exit 1; }; }
mkdir "$fixture/bin" "$fixture/nosudo"
# sudo -v records an approval; sudo -n works only while one exists.
cat > "$fixture/bin/sudo" <<'SUDO'
#!/bin/sh
printf '%s\n' "$*" >> "$SUDO_LOG"
case "$1" in
  -v) : > "$TICKET" ;;
  -n) [ -f "$TICKET" ] || exit 1 ;;
esac
SUDO
chmod +x "$fixture/bin/sudo"
export PATH="$fixture/bin:$PATH" TICKET="$fixture/ticket" SUDO_LOG="$fixture/sudo.log"
: > "$SUDO_LOG"
# Direct probe result comes from DIRECT; the sudo probe needs an approval and
# a running daemon (DAEMON=up).
DIRECT=2; DAEMON=up
docker_access_probe() {
  if [[ "$1" == direct ]]; then return "$DIRECT"; fi
  [[ -f "$TICKET" && "$DAEMON" == up ]]
}
lifecycle_verified_ids() { printf '%s\n' absent; }
state() {
  local rc=0 access
  access="$(docker_access_detect)" || rc=$?
  printf '%s:%s\n' "$rc" "${access:-}"
}
status() { lifecycle_status fluidweb-dev "$fixture" Development; }

# Each state has its own code, status and action message.
DIRECT=0;            [[ "$(state)" == 0:direct ]]; [[ "$(status)" == 'Not provisioned' ]]
DIRECT=3;            [[ "$(state)" == 3: ]]; [[ "$(status)" == 'Unknown (Docker is not installed)' ]]
DIRECT=1;            [[ "$(state)" == 4: ]]; [[ "$(status)" == 'Unknown (Docker is not running)' ]]
DIRECT=2; rm -f -- "$TICKET"
[[ "$(state)" == 5: ]]; [[ "$(status)" == 'Unknown (sudo approval required for Docker)' ]]
: > "$TICKET";       [[ "$(state)" == 0:sudo ]]; [[ "$(status)" == 'Not provisioned' ]]
DAEMON=down;         [[ "$(state)" == 4: ]]; [[ "$(status)" == 'Unknown (Docker is not running)' ]]
DAEMON=up
( PATH="$fixture/nosudo"; [[ "$(state)" == 6: ]]; [[ "$(status)" == 'Unknown (no Docker access for this user)' ]] )
# Status never prompts: only non-interactive sudo is used.
if grep -qvx -- '-n.*' "$SUDO_LOG"; then echo 'Status used interactive sudo' >&2; exit 1; fi

# Actions without a terminal: clear message, no prompt.
action() { select_docker_access "$@" </dev/null 2>&1; }
DIRECT=3; out="$(action || :)"; assert_contains "$out" 'Docker is not installed.'
DIRECT=1; out="$(action || :)"; assert_contains "$out" 'Docker is not running or not responding.'
DIRECT=2; rm -f -- "$TICKET"
out="$(action || :)"; assert_contains "$out" 'This operation requires interactive sudo approval.'
( PATH="$fixture/nosudo"; out="$(action || :)"; assert_contains "$out" 'no Docker access and sudo is not available.' )
# A valid approval is reused without asking again.
: > "$TICKET"; : > "$SUDO_LOG"
select_docker_access Nginx </dev/null
[[ "$DOCKER_ACCESS" == sudo ]]
if grep -qx -- '-v' "$SUDO_LOG"; then echo 'Valid approval was requested again' >&2; exit 1; fi
sudo_keepalive_stop
printf '%s\n' 'Docker access state tests passed.'

# Keepalive: refreshes the approval, and stops on success, error, Ctrl+C and
# when its owner ends. Nothing it started may remain.
gone() {
  local pid="$1" i
  for (( i = 0; i < 30; i++ )); do
    kill -0 "$pid" 2>/dev/null || return 0
    sleep 0.1
  done
  printf 'Keepalive %s still running\n' "$pid" >&2; return 1
}
# The loop naps with "sleep 1"; none of those may outlive it.
no_naps() {
  if pgrep -s 0 -fx 'sleep 1' >/dev/null; then echo 'A keepalive sleep was left running' >&2; return 1; fi
}
export SUDO_KEEPALIVE_INTERVAL=1
: > "$TICKET"; : > "$SUDO_LOG"
sudo_keepalive_start
pid="$SUDO_KEEPALIVE_PID"
sleep 2.5
grep -qx -- '-n -v' "$SUDO_LOG"
sudo_keepalive_start
[[ "$SUDO_KEEPALIVE_PID" == "$pid" ]]
# A subshell inherits the PID but cannot stop the owner's keepalive.
( sudo_keepalive_stop )
kill -0 "$pid"
sudo_keepalive_stop
gone "$pid"
[[ -z "$SUDO_KEEPALIVE_PID" ]]
no_naps
# Without an approval nothing starts and nothing prompts.
rm -f -- "$TICKET"
if sudo_keepalive_start; then exit 1; fi
[[ -z "$SUDO_KEEPALIVE_PID" ]]
: > "$TICKET"

# Long operations run in run_installation_flow; its end stops the keepalive.
flow_ok() { sudo_keepalive_start; printf '%s\n' "$SUDO_KEEPALIVE_PID" > "$fixture/pid"; }
flow_error() { sudo_keepalive_start; printf '%s\n' "$SUDO_KEEPALIVE_PID" > "$fixture/pid"; false; }
run_installation_flow flow_ok
gone "$(cat "$fixture/pid")"
rc=0; run_installation_flow flow_error || rc=$?
(( rc == 1 ))
gone "$(cat "$fixture/pid")"

# Ctrl+C in a shell with the installer's traps.
bash -c '
  source "$1/lib/docker.sh"
  trap "sudo_keepalive_stop" EXIT
  trap "exit 130" INT
  sudo_keepalive_start
  printf "%s\n" "$SUDO_KEEPALIVE_PID" > "$2/pid"
  sleep 30 & wait "$!"
' _ "$SCRIPT_DIR" "$fixture" &
shell=$!
for (( i = 0; i < 50; i++ )); do [[ -s "$fixture/pid" ]] && break; sleep 0.1; done
kill -INT "$shell"
rc=0; wait "$shell" || rc=$?
(( rc == 130 ))
gone "$(cat "$fixture/pid")"

# The owner is killed without running traps: the loop notices and ends.
rm -f -- "$fixture/pid"
bash -c '
  source "$1/lib/docker.sh"
  sudo_keepalive_start
  printf "%s\n" "$SUDO_KEEPALIVE_PID" > "$2/pid"
  sleep 30 & wait "$!"
' _ "$SCRIPT_DIR" "$fixture" &
shell=$!
for (( i = 0; i < 50; i++ )); do [[ -s "$fixture/pid" ]] && break; sleep 0.1; done
kill -KILL "$shell"; wait "$shell" 2>/dev/null || :
gone "$(cat "$fixture/pid")"

# A revoked approval ends the loop instead of prompting.
sudo_keepalive_start
pid="$SUDO_KEEPALIVE_PID"
rm -f -- "$TICKET"
gone "$pid"
SUDO_KEEPALIVE_PID=''
no_naps
printf '%s\n' 'Sudo keepalive tests passed.'

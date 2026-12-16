#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/installer/lib/log.sh"
source "$ROOT/installer/lib/ui.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT

# Stub terminal dimensions; tests never manipulate a real terminal.
UI_ALTERNATE=1
UI_SESSION_LOG="$fixture/events"
: > "$UI_SESSION_LOG"
ui_session_dimensions() { UI_SESSION_ROWS=24; UI_SESSION_COLS=160; }
ui_session_screen 'Installation & Administration'
ui_session_event INFO 'Installer started'
( ui_session_event OK 'Backend ready' )
ui_session_event FAILED $'Error\nline\033[2J'
[[ "$(wc -l < "$UI_SESSION_LOG")" == 3 ]]
[[ "$(cat "$UI_SESSION_LOG")" != *$'\033'* ]]
out="$(ui_session_panel_draw)"
[[ "$out" == *'SESSION LOG'* && "$out" == *'Backend ready'* && "$out" == *'Error line'* ]]
[[ "$out" == $'\0337'* && "$out" == *$'\0338' ]]
[[ "$out" != *$'\033[2J'* && "$out" != *$'\033[2K'* ]]
# Only insufficient terminal dimensions suppress the pane, not the journal.
ui_session_dimensions() { UI_SESSION_ROWS=24; UI_SESSION_COLS=100; }
[[ -z "$(ui_session_panel_draw)" ]]
ui_session_dimensions() { UI_SESSION_ROWS=24; UI_SESSION_COLS=160; }
# Regression: every screen (including installation forms and review) redraws
# the journal after the full-screen clear.
for section in 'System Requirements' 'Manage FluidWeb' \
  'New Installation / Environment' 'New Installation / Development / Configuration' \
  'New Installation / Development / Review' 'New Installation / Production / Configuration' \
  'Installation / Development' 'Installation / Host Dependencies' \
  'Manage / fluidweb-dev / Clean reinstall' 'Diagnostics'; do
  out="$(ui_screen "$section" '')"
  [[ "$out" == *$'\033[2J\033[H'*'SESSION LOG'*'Backend ready'* ]]
done
# A form redraw must preserve the value and leave the cursor in the input area.
out="$(
  ui_session_screen 'New Installation / Development / Configuration'
  ui_field selected 'Instance name' 'fluidweb-dev' <<< 'example'
  printf 'VALUE:%s' "$selected"
)"
[[ "$out" == *'SESSION LOG'*'VALUE:example'* ]]
# Running and completion are separate numbered events in the same fixed rows.
ui_session_event RUNNING 'Database'
ui_session_event OK 'Database'
out="$(ui_session_panel_draw)"
[[ "$out" == *'004 '*'[RUN] Database'* ]]
[[ "$out" == *'005 '*'[OK] Database'* ]]
[[ "$out" == *'Installer started'* && "$out" == *'Backend ready'* ]]
# Once a page fills, the new page starts from the next event; the original
# journal remains intact and can be browsed from the history menu.
for ((i=1;i<=30;i++)); do ui_session_event INFO "Event $i"; done
out="$(ui_session_panel_draw)"
[[ "$out" == *'Event 30'* && "$out" != *'Installer started'* ]]
[[ "$out" == *'2/2 (35 events)'* ]]
[[ "$(wc -l < "$UI_SESSION_LOG")" == 35 ]]
[[ "$(head -n 1 "$UI_SESSION_LOG")" == *'Installer started'* ]]
# Toggling hides only the painted rectangle. Hidden events are retained,
# and changing screens or running an installation subshell cannot show it.
ui_session_panel_draw >/dev/null
ui_session_toggle > "$fixture/hidden"
[[ "$UI_SESSION_VISIBLE" == 0 ]]
[[ "$(cat "$fixture/hidden")" == $'\0337'*$'\0338' ]]
[[ "$(cat "$fixture/hidden")" != *$'\033[2J'* ]]
[[ -z "$(ui_session_panel_draw)" ]]
( ui_session_event INFO 'Recorded while hidden' )
ui_session_screen 'Installation / Development'
[[ -z "$(ui_session_panel_draw)" ]]
[[ "$(cat "$UI_SESSION_LOG")" == *'Recorded while hidden'* ]]
ui_session_toggle > "$fixture/shown"
[[ "$UI_SESSION_VISIBLE" == 1 ]]
[[ "$(cat "$fixture/shown")" == *'Recorded while hidden'* ]]
# The selector handles the toggle twice without returning or clearing.
toggle_action() {
  [[ "$1" == session-toggle ]] || return 1
  ui_session_toggle
}
menu_select selected session-toggle --on-select toggle_action \
  'session-toggle|Session log' 'back|Exit' \
  <<< $'\n\n\033[B\n' > "$fixture/menu"
[[ "$selected" == back && "$UI_SESSION_VISIBLE" == 1 ]]
[[ "$(cat "$fixture/menu")" != *$'\033[2J'* ]]
# Progress states append once and survive a subshell.
(
  UI_ALTERNATE=0
  ui_progress_init Database
  ui_progress_update 0 RUNNING >/dev/null
  ui_progress_update 0 OK >/dev/null
  ui_progress_end
)
[[ "$(cat "$UI_SESSION_LOG")" == *$'\tOK\tDatabase'* ]]
# Word wrap: do not cut ordinary words; preserve long unbroken paths,
# continuation indentation, and event-level colors across page boundaries.
declare -a wrapped=() layout=() layout_levels=()
ui_session_wrap wrapped $'05:03:37\tINFO\tThe current user cannot access the local Docker daemon.' 2 41
[[ "${wrapped[0]}" == '002 05:03:37 [INFO] The current user' ]]
[[ "${wrapped[1]}" == '                    cannot access the' ]]
[[ "${wrapped[2]}" == '                    local Docker daemon.' ]]
for line in "${wrapped[@]}"; do (( ${#line} <= 41 )); done
ui_session_wrap wrapped $'05:03:37\tFAILED\tabcdefghijklmnopqrstuvwxyz0123456789' 3 35
joined=''
for line in "${wrapped[@]}"; do
  (( ${#line} <= 35 ))
  joined+="${line:19}"
done
[[ "$joined" == 'abcdefghijklmnopqrstuvwxyz0123456789' ]]
ui_session_layout layout layout_levels 41 3 \
  $'05:03:37\tOK\tShort' \
  $'05:03:37\tINFO\tThe current user cannot access the local Docker daemon.'
[[ "${#layout[@]}" == 6 ]]
[[ -z "${layout[1]}" && -z "${layout[2]}" ]]
[[ "${layout[3]}" == '002 05:03:37 [INFO] The current user' ]]
[[ "${layout_levels[5]}" == INFO ]]
# End-to-end pane uses wrapped rows, even at minimum supported width.
(
  UI_SESSION_LOG="$fixture/wrap-events"
  : > "$UI_SESSION_LOG"
  ui_session_event INFO 'The current user cannot access the local Docker daemon.'
  ui_session_dimensions() { UI_SESSION_ROWS=24; UI_SESSION_COLS=142; }
  ui_session_screen 'Installation & Administration'
  out="$(ui_session_panel_draw)"
  [[ "$out" == *'The current user'*'cannot access the'*'local Docker daemon.'* ]]
)
UI_ALTERNATE=0
[[ -z "$(ui_session_panel_draw)" ]]
ui_session_end
[[ ! -e "$fixture/events" ]]
printf '%s\n' 'ANSI session log tests passed.'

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
# Narrow and full-width detail views suppress the pane, not the journal.
ui_session_dimensions() { UI_SESSION_ROWS=24; UI_SESSION_COLS=100; }
[[ -z "$(ui_session_panel_draw)" ]]
ui_session_dimensions() { UI_SESSION_ROWS=24; UI_SESSION_COLS=160; }
ui_session_screen 'System Requirements'
[[ -z "$(ui_session_panel_draw)" ]]
ui_session_screen 'Manage FluidWeb'
[[ "$(ui_session_panel_draw)" == *'Backend ready'* ]]
# More than one screen of events shows the latest messages.
for ((i=1;i<=30;i++)); do ui_session_event INFO "Event $i"; done
out="$(ui_session_panel_draw)"
[[ "$out" == *'Event 30'* && "$out" != *'Installer started'* ]]
# Progress states append once and survive a subshell.
(
  UI_ALTERNATE=0
  ui_progress_init Database
  ui_progress_update 0 RUNNING >/dev/null
  ui_progress_update 0 OK >/dev/null
  ui_progress_end
)
[[ "$(cat "$UI_SESSION_LOG")" == *'Database: OK'* ]]
UI_ALTERNATE=0
[[ -z "$(ui_session_panel_draw)" ]]
ui_session_end
[[ ! -e "$fixture/events" ]]
printf '%s\n' 'ANSI session log tests passed.'

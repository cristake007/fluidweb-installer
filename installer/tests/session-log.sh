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
# Full history viewer: use plain selection to browse previous pages.
out="$(
  UI_ALTERNATE=0
  ui_session_history <<< $'previous\nprevious\nback'
)"
[[ "$out" == *'Installer started'* && "$out" == *'Event 30'* ]]
[[ "$out" == *'[RUN] Database'* && "$out" == *'[OK] Database'* ]]
# Progress states append once and survive a subshell.
(
  UI_ALTERNATE=0
  ui_progress_init Database
  ui_progress_update 0 RUNNING >/dev/null
  ui_progress_update 0 OK >/dev/null
  ui_progress_end
)
[[ "$(cat "$UI_SESSION_LOG")" == *$'\tOK\tDatabase'* ]]
UI_ALTERNATE=0
[[ -z "$(ui_session_panel_draw)" ]]
ui_session_end
[[ ! -e "$fixture/events" ]]
printf '%s\n' 'ANSI session log tests passed.'

#!/usr/bin/env bash
# Session event journal + right-side ANSI panel. No background processes.
# The shared private file survives the installation subshell; the parent owns it.
UI_SESSION_LOG=''
UI_SESSION_PANEL=0
UI_SESSION_COL=0
UI_SESSION_WIDTH=0

ui_session_begin() {
  (( UI_ALTERNATE )) || return 0
  UI_SESSION_LOG="$(umask 077; mktemp /tmp/fluidweb-session.XXXXXXXX)" || {
    UI_SESSION_LOG=''; return 0;
  }
  ui_session_event INFO 'Installer started'
}

ui_session_end() {
  if [[ -n "$UI_SESSION_LOG" ]]; then
    rm -f -- "$UI_SESSION_LOG"
    UI_SESSION_LOG=''
  fi
}

ui_session_event() {
  local level="$1" message="$2" stamp
  [[ -n "$UI_SESSION_LOG" && -f "$UI_SESSION_LOG" ]] || return 0
  case "$level" in INFO|RUNNING|OK|FAILED) ;; *) return 0 ;; esac
  # Treat messages as text, not escape sequences. Keep one bounded line/event.
  message="${message//[[:cntrl:]]/ }"
  message="${message:0:240}"
  printf -v stamp '%(%H:%M:%S)T' -1
  printf '%s\t%s\t%s\n' "$stamp" "$level" "$message" >> "$UI_SESSION_LOG" || :
}

ui_session_dimensions() {
  local size
  size="$(stty size 2>/dev/null)" || return 1
  [[ "$size" =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]] || return 1
  UI_SESSION_ROWS="${BASH_REMATCH[1]}"
  UI_SESSION_COLS="${BASH_REMATCH[2]}"
}

# Only menus with short, bounded labels and progress views use the pane.
# Detailed inventories/review/forms retain the full width; the journal remains.
ui_session_screen() {
  UI_SESSION_PANEL=0
  case "$1" in
    'Installation & Administration'|'Manage Installations'|'Manage FluidWeb'|'New Installation / Environment'|'Installation / Host Dependencies')
      UI_SESSION_PANEL=1 ;;
  esac
}

ui_session_panel_draw() {
  local start count index row stamp level message color line width border
  local -a entries=()
  (( UI_ALTERNATE && UI_SESSION_PANEL )) || return 0
  [[ -n "$UI_SESSION_LOG" && -f "$UI_SESSION_LOG" ]] || return 0
  ui_session_dimensions || return 0
  # Leave at least 100 columns to the existing UI and one spare column to
  # prevent terminal autowrap. A narrow terminal simply has no side pane.
  (( UI_SESSION_COLS >= 142 && UI_SESSION_ROWS >= 18 )) || return 0
  width=40
  UI_SESSION_COL=$(( UI_SESSION_COLS - width ))
  UI_SESSION_WIDTH=$width
  mapfile -t entries < "$UI_SESSION_LOG"
  count=$(( UI_SESSION_ROWS - 5 ))
  start=$(( ${#entries[@]} - count ))
  (( start >= 0 )) || start=0
  # DECSC/DECRC preserve the cursor used by the existing menu/progress UI.
  # Paint only the right-hand rectangle; never erase an entire terminal line.
  printf '\0337'
  printf '\033[1;%dH%b%-*s%b' "$UI_SESSION_COL" "$CYAN" "$width" 'SESSION LOG' "$NC"
  printf -v border '%*s' "$width" ''
  border="${border// /-}"
  printf '\033[2;%dH%b%s%b' "$UI_SESSION_COL" "$CYAN" "$border" "$NC"
  for ((row=3;row<=UI_SESSION_ROWS-2;row++)); do
    index=$((start + row - 3))
    line=''; color=''
    if (( index < ${#entries[@]} )); then
      IFS=$'\t' read -r stamp level message <<< "${entries[index]}"
      case "$level" in
        OK) color="$GREEN" ;;
        FAILED) color="$RED" ;;
        RUNNING) color="$YELLOW" ;;
        *) color="$CYAN" ;;
      esac
      line="$stamp $message"
      line="${line:0:width}"
    fi
    printf '\033[%d;%dH%b%-*s%b' "$row" "$UI_SESSION_COL" "$color" "$width" "$line" "$NC"
  done
  printf '\0338'
}

# Repaint after a terminal message only when it is actually printed to the TTY.
# Captured command output must never acquire cursor-control sequences.
ui_session_message() {
  local level="$1" message="$2"
  ui_session_event "$level" "$message"
  if [[ -t 1 ]]; then ui_session_panel_draw; fi
}

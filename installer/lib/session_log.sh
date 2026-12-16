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

# Every screen shares the session journal. The renderer alone decides
# whether the terminal is wide/tall enough for a right-hand panel.
ui_session_screen() {
  if [[ "$1" == 'Session Log / History' ]]; then
    UI_SESSION_PANEL=0
  else
    UI_SESSION_PANEL=1
  fi
}

# Wrap only the message, keeping the event number, time and status on its
# first line. Continuations align beneath the message. Long unbroken tokens
# (e.g. paths) are split at the available width rather than clipped.
ui_session_wrap() {
  local -n _wrap_output="$1"
  local _entry="$2" _number="$3" _width="$4"
  local _stamp _level _message _status _prefix _indent _leader _limit _chunk _take
  _wrap_output=()
  (( _width > 0 )) || return 1
  IFS=$'\t' read -r _stamp _level _message <<< "$_entry"
  case "$_level" in
    RUNNING) _status=RUN ;;
    FAILED) _status=ERR ;;
    OK) _status=OK ;;
    *) _status=INFO ;;
  esac
  printf -v _prefix '%03d %s [%s] ' "$_number" "$_stamp" "$_status"
  if (( _width <= ${#_prefix} + 4 )); then
    _message="$_prefix$_message"
    _prefix=''
  fi
  printf -v _indent '%*s' "${#_prefix}" ''
  _leader="$_prefix"
  while :; do
    _limit=$(( _width - ${#_leader} ))
    if (( ${#_message} <= _limit )); then
      _wrap_output+=("$_leader$_message")
      break
    fi
    _chunk="${_message:0:_limit}"
    _take=$_limit
    if [[ "${_message:_limit:1}" != ' ' && "$_chunk" == *' '* ]]; then
      _chunk="${_chunk% *}"
      _take=${#_chunk}
      if (( _take == 0 )); then
        _take=$_limit
        _chunk="${_message:0:_take}"
      fi
    fi
    _wrap_output+=("$_leader$_chunk")
    _message="${_message:_take}"
    while [[ "$_message" == ' '* ]]; do _message="${_message:1}"; done
    _leader="$_indent"
  done
}

# One layout for the side pane and the full history. Pagination counts
# rendered rows; keep an event together when it fits on a single page.
ui_session_layout() {
  local -n _layout_rows="$1" _layout_levels="$2"
  local _width="$3" _capacity="$4"
  shift 4
  local _entry _level _stamp _message _line _used _remaining _number=0
  local -a _wrapped=()
  _layout_rows=()
  _layout_levels=()
  (( _width > 0 && _capacity > 0 )) || return 1
  for _entry in "$@"; do
    _number=$((_number + 1))
    IFS=$'\t' read -r _stamp _level _message <<< "$_entry"
    ui_session_wrap _wrapped "$_entry" "$_number" "$_width" || return 1
    _used=$(( ${#_layout_rows[@]} % _capacity ))
    _remaining=$(( _capacity - _used ))
    if (( ${#_wrapped[@]} <= _capacity && ${#_wrapped[@]} > _remaining )); then
      while (( _remaining > 0 )); do
        _layout_rows+=('')
        _layout_levels+=('')
        _remaining=$((_remaining - 1))
      done
    fi
    for _line in "${_wrapped[@]}"; do
      _layout_rows+=("$_line")
      _layout_levels+=("$_level")
    done
  done
}

ui_session_panel_draw() {
  local start count index row color line width border heading total page pages row_count
  local -a entries=() rendered=() levels=()
  (( UI_ALTERNATE && UI_SESSION_PANEL )) || return 0
  [[ -n "$UI_SESSION_LOG" && -f "$UI_SESSION_LOG" ]] || return 0
  ui_session_dimensions || return 0
  # Leave at least 100 columns to the existing UI and one spare column to
  # prevent terminal autowrap. A narrow terminal simply has no side pane.
  (( UI_SESSION_COLS >= 142 && UI_SESSION_ROWS >= 18 )) || return 0
  width=$(( UI_SESSION_COLS - 101 ))
  if (( width > 72 )); then width=72; fi
  UI_SESSION_COL=$(( UI_SESSION_COLS - width ))
  UI_SESSION_WIDTH=$width
  mapfile -t entries < "$UI_SESSION_LOG"
  total=${#entries[@]}
  count=$(( UI_SESSION_ROWS - 4 ))
  # Append to fixed rows; start a new page when wrapped lines no longer fit.
  ui_session_layout rendered levels "$width" "$count" "${entries[@]}" || return 0
  row_count=${#rendered[@]}
  page=0
  if (( row_count > 0 )); then page=$(( (row_count - 1) / count )); fi
  start=$(( page * count ))
  pages=$(( page + 1 ))
  printf -v heading 'SESSION LOG  %d/%d (%d events)' "$((page + 1))" "$pages" "$total"
  # DECSC/DECRC preserve the cursor used by the existing menu/progress UI.
  # Paint only the right-hand rectangle; never erase an entire terminal line.
  printf '\0337'
  printf '\033[1;%dH%b%-*s%b' "$UI_SESSION_COL" "$CYAN" "$width" "$heading" "$NC"
  printf -v border '%*s' "$width" ''
  border="${border// /-}"
  printf '\033[2;%dH%b%s%b' "$UI_SESSION_COL" "$CYAN" "$border" "$NC"
  for ((row=3;row<=UI_SESSION_ROWS-2;row++)); do
    index=$((start + row - 3))
    line=''; color=''
    if (( index < row_count )); then
      case "${levels[index]}" in
        OK) color="$GREEN" ;;
        FAILED) color="$RED" ;;
        RUNNING) color="$YELLOW" ;;
        INFO) color="$CYAN" ;;
      esac
      line="${rendered[index]}"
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

# Browse all immutable entries without adding navigation events to the journal.
# This viewer also works when the terminal is too narrow for the side pane.
ui_session_history() {
  local page=0 initialized=0 count total last start end i choice cols rows width row_count
  local -a entries=() actions=() rendered=() levels=()
  while true; do
    ui_screen 'Session Log / History' ''
    rows=24; cols=80
    if ui_session_dimensions; then rows="$UI_SESSION_ROWS"; cols="$UI_SESSION_COLS"; fi
    count=$(( rows > 15 ? rows - 12 : 1 ))
    entries=()
    if [[ -n "$UI_SESSION_LOG" && -f "$UI_SESSION_LOG" ]]; then
      mapfile -t entries < "$UI_SESSION_LOG"
    fi
    total=${#entries[@]}
    width=$(( cols > 1 ? cols - 1 : 1 ))
    ui_session_layout rendered levels "$width" "$count" "${entries[@]}" || return 1
    row_count=${#rendered[@]}
    last=0
    if (( row_count > 0 )); then last=$(( (row_count - 1) / count )); fi
    if (( ! initialized )); then page=$last; initialized=1; fi
    if (( page > last )); then page=$last; fi
    start=$(( page * count ))
    end=$(( start + count ))
    if (( end > row_count )); then end=$row_count; fi
    printf 'Page %d of %d | %d events\n\n' "$((page + 1))" "$((last + 1))" "$total"
    if (( total == 0 )); then printf '%s\n' 'No session events.'; fi
    for ((i=start;i<end;i++)); do
      printf '%s\n' "${rendered[i]}"
    done
    printf '\n'
    actions=()
    if (( page > 0 )); then actions+=('previous|Previous page'); fi
    if (( page < last )); then actions+=('next|Next page'); fi
    actions+=('back|Back')
    menu_select choice back "${actions[@]}" || return 0
    case "$choice" in
      previous) if (( page > 0 )); then page=$((page - 1)); fi ;;
      next) if (( page < last )); then page=$((page + 1)); fi ;;
      back) return 0 ;;
    esac
  done
}

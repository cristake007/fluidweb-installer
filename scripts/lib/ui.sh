#!/usr/bin/env bash
# Native Bash/ANSI UI. All menus share one selector and semantic action IDs.
UI_ALTERNATE=0
UI_BOLD='\033[1m'

ui_begin() {
  if [[ -t 0 && -t 1 && -n "${TERM:-}" && "${TERM}" != dumb && "${FLUIDWEB_PLAIN:-0}" != 1 ]]; then
    UI_ALTERNATE=1
    printf '\033[?1049h'
  else
    RED='' GREEN='' YELLOW='' CYAN='' UI_BOLD='' NC=''
  fi
  if [[ -n "${NO_COLOR+x}" ]]; then
    RED='' GREEN='' YELLOW='' CYAN='' UI_BOLD='' NC=''
  fi
}

ui_end() {
  if (( UI_ALTERNATE )); then
    printf '\033[0m\033[?25h\033[?1049l'
  fi
}

# Center each header line within the existing 60-column frame.
ui_header_line() {
  local line="$1" color="${2:-}" padding
  padding=$(( (60 - ${#line}) / 2 ))
  (( padding >= 0 )) || padding=0
  printf '%*s%b%s%b\n' "$padding" '' "$color" "$line" "$NC"
}

ui_screen() {
  local section="$1" banner="${2-UI PREVIEW | Sample data only | No system changes}"
  if (( UI_ALTERNATE )); then
    printf '\033[2J\033[H'
  fi
  printf '\n%b%s%b\n' "$CYAN" '============================================================' "$NC"
  ui_header_line 'FluidWeb Platform Manager' "$GREEN"
  ui_header_line "$section"
  printf '%b%s%b\n\n' "$CYAN" '============================================================' "$NC"
  if [[ -n "$banner" ]]; then
    echo_info "$banner"
    printf '\n'
  fi
}

# A pasted block arrives at once. Discard what is left of it, so its lines
# never answer later questions. Succeeds when the rest contained text.
ui_discard_paste() {
  local _chunk _text=1
  [[ -t 0 ]] || return 1
  while true; do
    _chunk=''
    IFS= read -rs -N 1024 -t 0.1 _chunk || :
    [[ -n "$_chunk" ]] || return "$_text"
    if [[ "$_chunk" == *[![:space:]]* ]]; then _text=0; fi
  done
}

pause() {
  echo_info 'Press Enter to continue...'
  if [[ -t 0 ]]; then
    IFS= read -r || true
    ui_discard_paste || :
  fi
}

# Read one key without permanently changing the terminal mode.
# ESC alone is Back; CSI/SS3 Up and Down are supported across common terminals.
ui_read_key() {
  local _key='' _prefix='' _suffix=''
  IFS= read -rsn1 _key || return 1
  case "$_key" in
    '') printf '%s' enter ;;
    $'\e')
      if ! IFS= read -rsn1 -t 0.20 _prefix; then
        printf '%s' back
      elif [[ "$_prefix" == '[' || "$_prefix" == O ]]; then
        if IFS= read -rsn1 -t 0.20 _suffix; then
          case "$_suffix" in
            A) printf '%s' up ;;
            B) printf '%s' down ;;
            5|6)
              IFS= read -rsn1 -t 0.20 _prefix || :
              if [[ "$_suffix" == 5 ]]; then printf '%s' pageup; else printf '%s' pagedown; fi ;;
            *) printf '%s' ignore ;;
          esac
        else
          printf '%s' ignore
        fi
      else
        printf '%s' ignore
      fi
      ;;
    *)
      # Text has no meaning in a menu; the newline of a paste must not select.
      ui_discard_paste || :
      printf '%s' ignore ;;
  esac
}

# Format one row using the same palette color as informational messages.
ui_menu_row() {
  local _row_result="$1" _row_label="$2" _row_active="$3" _row_cols="$4"
  if (( _row_cols > 4 && ${#_row_label} > _row_cols - 3 )); then
    _row_label="${_row_label:0:_row_cols-3}"
  fi
  if (( _row_active )); then
    printf -v "$_row_result" '%b%b> %s%b' "$YELLOW" "$UI_BOLD" "$_row_label" "$NC"
  else
    printf -v "$_row_result" '  %s' "$_row_label"
  fi
}

# Contract: result variable, default action ID, then ID|label entries.
# Every menu contains a back action (label Back, Cancel or Exit).
menu_select() {
  local _result="$1" _default="$2"
  shift 2
  local -a _ids=() _labels=()
  local _entry _id _label _index=0 _back=-1 _i _key _answer
  for _entry in "$@"; do
    IFS='|' read -r _id _label <<< "$_entry"
    _ids+=("$_id")
    _labels+=("$_label")
    _i=$((${#_ids[@]} - 1))
    [[ "$_id" != "$_default" ]] || _index=$_i
    [[ "$_id" != back ]] || _back=$_i
  done
  local _count=${#_ids[@]}
  (( _count > 0 && _back >= 0 )) || return 2

  if (( ! UI_ALTERNATE )); then
    # Plain/redirected mode is the same selector contract, not a second numeric menu.
    while true; do
      for _i in "${!_ids[@]}"; do
        printf '  %-13s %s\n' "${_ids[_i]}" "${_labels[_i]}"
      done
      printf '\nSelect action [%s]: ' "${_ids[_index]}"
      IFS= read -r _answer || return 1
      _answer="${_answer:-${_ids[_index]}}"
      for _i in "${!_ids[@]}"; do
        if [[ "$_answer" == "${_ids[_i]}" || "$_answer" == "${_labels[_i]}" ]]; then
          printf -v "$_result" '%s' "${_ids[_i]}"
          return 0
        fi
      done
      echo_error 'Invalid action. Enter an action name.'
    done
  fi

  # Render once, then update only changed rows. A single buffered printf
  # avoids the clear-and-redraw flash. The cursor stays below the menu.
  local _rows=24 _cols=80 _size _start=0 _visible _old_index _old_start
  local _frame='' _line _offset _active
  if command -v stty >/dev/null 2>&1; then
    _size="$(stty size 2>/dev/null || true)"
    if [[ "$_size" =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]]; then
      (( BASH_REMATCH[1] > 0 )) && _rows=${BASH_REMATCH[1]}
      (( BASH_REMATCH[2] > 0 )) && _cols=${BASH_REMATCH[2]}
    fi
  fi
  _visible=$(( _rows > 4 ? _rows - 3 : 1 ))
  (( _visible > _count )) && _visible=$_count
  if (( _index >= _visible )); then _start=$(( _index - _visible + 1 )); fi

  for ((_i=_start; _i<_start+_visible; _i++)); do
    _active=$(( _i == _index ))
    ui_menu_row _line "${_labels[_i]}" "$_active" "$_cols"
    printf -v _frame '%s%s\n' "$_frame" "$_line"
  done
  printf '\033[?25l%s' "$_frame"

  while true; do
    if ! _key="$(ui_read_key)"; then
      printf '\033[?25h'
      return 1
    fi
    _old_index=$_index
    _old_start=$_start
    case "$_key" in
      up) if (( _index > 0 )); then _index=$(( _index - 1 )); fi ;;
      down) if (( _index < _count - 1 )); then _index=$(( _index + 1 )); fi ;;
      enter)
        printf '\033[?25h'
        printf -v "$_result" '%s' "${_ids[_index]}"
        return 0 ;;
      back)
        printf '\033[?25h'
        printf -v "$_result" '%s' "${_ids[_back]}"
        return 0 ;;
    esac
    # Ignore unrelated keys and attempts to move past either boundary.
    (( _index != _old_index )) || continue
    if (( _index < _start )); then _start=$_index; fi
    if (( _index >= _start + _visible )); then _start=$(( _index - _visible + 1 )); fi

    _frame=''
    for ((_i=_start; _i<_start+_visible; _i++)); do
      if (( _start == _old_start && _i != _old_index && _i != _index )); then
        continue
      fi
      _active=$(( _i == _index ))
      ui_menu_row _line "${_labels[_i]}" "$_active" "$_cols"
      _offset=$(( _visible - (_i - _start) ))
      if (( _start != _old_start )); then
        # A small terminal may need a new viewport. Clear each changed row,
        # not the whole menu, because labels can have different lengths.
        printf -v _frame '%s\033[%dA\r\033[2K%s\033[%dB\r' "$_frame" "$_offset" "$_line" "$_offset"
      else
        printf -v _frame '%s\033[%dA\r%s\033[%dB\r' "$_frame" "$_offset" "$_line" "$_offset"
      fi
    done
    printf '%s' "$_frame"
  done
}

# Scroll text inside the installer screen, starting at its end. Nothing is left
# in the terminal afterwards. Needs the alternate screen.
ui_view_text() {
  local _section="$1" _text="$2" _line _size _rows=24 _cols=80 _height _top _last _i _key _frame
  local -a _lines=()
  _size="$(stty size 2>/dev/null || true)"
  if [[ "$_size" =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]]; then
    if (( BASH_REMATCH[1] > 0 )); then _rows=${BASH_REMATCH[1]}; fi
    if (( BASH_REMATCH[2] > 0 )); then _cols=${BASH_REMATCH[2]}; fi
  fi
  while IFS= read -r _line; do
    _line="${_line//$'\t'/    }"
    while (( ${#_line} > _cols )); do
      _lines+=("${_line:0:_cols}"); _line="${_line:_cols}"
    done
    _lines+=("$_line")
  done <<< "$_text"
  # ui_screen uses six rows; an empty row and the help line close the page.
  _height=$(( _rows > 11 ? _rows - 8 : 3 ))
  _last=$(( ${#_lines[@]} > _height ? ${#_lines[@]} - _height : 0 ))
  _top=$_last
  ui_screen "$_section" ''
  printf '\033[?25l'
  while true; do
    _frame=$'\033[7;1H'
    for (( _i = _top; _i < _top + _height; _i++ )); do
      _frame+="${_lines[_i]:-}"$'\033[K\n'
    done
    printf '%s\033[K\n%b%s%b\033[K' "$_frame" "$YELLOW" 'Up/Down, PgUp/PgDn: scroll | Enter: back' "$NC"
    _key="$(ui_read_key)" || break
    case "$_key" in
      up) _top=$(( _top - 1 )) ;;
      down) _top=$(( _top + 1 )) ;;
      pageup) _top=$(( _top - _height )) ;;
      pagedown) _top=$(( _top + _height )) ;;
      enter|back) break ;;
    esac
    if (( _top > _last )); then _top=$_last; fi
    if (( _top < 0 )); then _top=0; fi
  done
  printf '\033[?25h'
}

ui_field() {
  local result="$1" label="$2" default="$3" answer
  # Remember the position, so a refused paste can be erased from the screen.
  if (( UI_ALTERNATE )); then printf '\0337'; fi
  while true; do
    printf '%b%s [%s]:%b ' "$YELLOW" "$label" "$default" "$NC"
    IFS= read -r answer || return 1
    ui_discard_paste || break
    if (( UI_ALTERNATE )); then printf '\0338\033[J'; fi
    echo_error 'More than one line was pasted. Nothing was used; enter a single value.'
  done
  [[ "$answer" != :back ]] || return 1
  printf -v "$result" '%s' "${answer:-$default}"
}

ui_preview_action() {
  echo_info 'Preview only: this operation is not implemented.'
  printf '%s\n' 'No commands were run and no changes were saved.'
  pause
}

# Progress presentation only. The caller owns execution, verification and logs.
# Initialize once, then update a zero-based row from WAITING to RUNNING to OK/FAILED.
UI_PROGRESS_LABELS=()
UI_PROGRESS_STATES=()
UI_PROGRESS_INLINE=0
UI_PROGRESS_WIDTH=60

ui_progress_row() {
  local _p_result="$1" _p_label="$2" _p_state="$3" _p_display="$3"
  local _p_color='' _p_dots='' _p_available _p_count
  case "$_p_state" in
    WAITING) ;;
    RUNNING) _p_color="$YELLOW"; if [[ -n "${4:-}" ]]; then _p_display="$4%"; fi ;;
    OK) _p_color="$GREEN" ;;
    FAILED) _p_color="$RED" ;;
    *) return 2 ;;
  esac
  _p_available=$(( UI_PROGRESS_WIDTH - 14 ))
  if (( ${#_p_label} > _p_available - 2 )); then
    _p_label="${_p_label:0:_p_available-2}"
  fi
  _p_count=$(( _p_available - ${#_p_label} ))
  printf -v _p_dots '%*s' "$_p_count" ''
  _p_dots="${_p_dots// /.}"
  printf -v "$_p_result" '%s %s %b%b%-11s%b' \
    "$_p_label" "$_p_dots" "$_p_color" "$UI_BOLD" "[ $_p_display ]" "$NC"
}

ui_progress_init() {
  UI_PROGRESS_LABELS=("$@")
  UI_PROGRESS_STATES=()
  UI_PROGRESS_INLINE=0
  UI_PROGRESS_WIDTH=60
  local _p_size _p_rows=24 _p_cols=80 _p_label _p_line _p_frame=''
  if (( UI_ALTERNATE )) && command -v stty >/dev/null 2>&1; then
    _p_size="$(stty size 2>/dev/null || true)"
    if [[ "$_p_size" =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]]; then
      _p_rows=${BASH_REMATCH[1]}
      _p_cols=${BASH_REMATCH[2]}
    fi
    if (( _p_rows > ${#UI_PROGRESS_LABELS[@]} + 1 && _p_cols >= 30 )); then
      UI_PROGRESS_INLINE=1
      if (( _p_cols <= UI_PROGRESS_WIDTH )); then UI_PROGRESS_WIDTH=$(( _p_cols - 1 )); fi
    fi
  fi
  for _p_label in "${UI_PROGRESS_LABELS[@]}"; do
    UI_PROGRESS_STATES+=(WAITING)
    if (( UI_PROGRESS_INLINE )); then
      ui_progress_row _p_line "$_p_label" WAITING
      printf -v _p_frame '%s%s\n' "$_p_frame" "$_p_line"
    fi
  done
  if (( UI_PROGRESS_INLINE )); then
    printf '\033[?25l%s' "$_p_frame"
  fi
  return 0
}

ui_progress_update() {
  local _p_index="$1" _p_next="$2" _p_line _p_offset
  [[ "$_p_index" =~ ^(0|[1-9][0-9]*)$ ]] || return 2
  (( _p_index < ${#UI_PROGRESS_LABELS[@]} )) || return 2
  case "${UI_PROGRESS_STATES[_p_index]}:$_p_next" in
    WAITING:RUNNING|RUNNING:OK|RUNNING:FAILED) ;;
    *) return 2 ;;
  esac
  UI_PROGRESS_STATES[_p_index]="$_p_next"
  ui_progress_row _p_line "${UI_PROGRESS_LABELS[_p_index]}" "$_p_next"
  if (( UI_PROGRESS_INLINE )); then
    _p_offset=$(( ${#UI_PROGRESS_LABELS[@]} - _p_index ))
    printf '\033[%dA\r%s\033[%dB\r' "$_p_offset" "$_p_line" "$_p_offset"
  else
    printf '%s\n' "$_p_line"
  fi
}

# Report completed milestones in the current running row without adding rows
# or mixing terminal control sequences into captured diagnostic output.
ui_progress_percent() {
  local _p_index="$1" _p_percent="$2" _p_line _p_offset
  [[ "$_p_index" =~ ^(0|[1-9][0-9]*)$ && "$_p_percent" =~ ^(0|[1-9][0-9]?|100)$ ]] || return 2
  (( _p_index < ${#UI_PROGRESS_LABELS[@]} )) || return 2
  [[ "${UI_PROGRESS_STATES[_p_index]}" == RUNNING ]] || return 2
  ui_progress_row _p_line "${UI_PROGRESS_LABELS[_p_index]}" RUNNING "$_p_percent"
  if (( UI_PROGRESS_INLINE )); then
    _p_offset=$(( ${#UI_PROGRESS_LABELS[@]} - _p_index ))
    printf '\033[%dA\r%s\033[%dB\r' "$_p_offset" "$_p_line" "$_p_offset"
  else
    printf '%s\n' "$_p_line"
  fi
}

# The operation receives an optional milestone callback as its last argument.
# Bash dynamic scope carries the row index into its command substitution.
# FD 3 preserves the original display while stdout/stderr are captured.
ui_progress_report() {
  ui_progress_percent "$_ui_capture_index" "$1" >&3
}

ui_progress_capture() {
  local _ui_capture_result="$1" _ui_capture_index="$2" _ui_capture_output _ui_capture_rc=0
  shift 2
  ui_progress_percent "$_ui_capture_index" 0
  { _ui_capture_output="$("$@" ui_progress_report 2>&1)" || _ui_capture_rc=$?; } 3>&1
  printf -v "$_ui_capture_result" '%s' "$_ui_capture_output"
  return "$_ui_capture_rc"
}

ui_progress_end() {
  if (( UI_PROGRESS_INLINE )); then printf '\033[?25h'; fi
  UI_PROGRESS_INLINE=0
  UI_PROGRESS_LABELS=()
  UI_PROGRESS_STATES=()
}

#!/usr/bin/env bash
# Native Bash/ANSI UI. All menus share one selector and semantic action IDs.
UI_ALTERNATE=0

ui_begin() {
  if [[ -t 0 && -t 1 && -n "${TERM:-}" && "${TERM}" != dumb && "${FLUIDWEB_PLAIN:-0}" != 1 ]]; then
    UI_ALTERNATE=1
    printf '\033[?1049h'
  else
    RED='' GREEN='' YELLOW='' CYAN='' NC=''
  fi
  if [[ -n "${NO_COLOR+x}" ]]; then
    RED='' GREEN='' YELLOW='' CYAN='' NC=''
  fi
}

ui_end() {
  if (( UI_ALTERNATE )); then
    printf '\033[0m\033[?25h\033[?1049l'
  fi
}

ui_screen() {
  local section="$1"
  if (( UI_ALTERNATE )); then
    printf '\033[2J\033[H'
  fi
  printf '\n%b%s%b\n' "$CYAN" '============================================================' "$NC"
  printf '%b%s%b\n' "$GREEN" '             FluidWeb Platform Manager' "$NC"
  printf '%s\n' '             Installation & Administration'
  printf '%b%s%b\n\n' "$CYAN" '============================================================' "$NC"
  echo_info 'UI PREVIEW | Sample data only | No system changes'
  printf '\n%s\n' "$section"
  printf '%s\n\n' '------------------------------------------------------------'
}

pause() {
  echo_info 'Press Enter to continue...'
  if [[ -t 0 ]]; then
    IFS= read -r || true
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
            *) printf '%s' ignore ;;
          esac
        else
          printf '%s' ignore
        fi
      else
        printf '%s' ignore
      fi
      ;;
    *) printf '%s' ignore ;;
  esac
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

  # Repaint from the bottom of the previous menu, even if the screen scrolled.
  # stty is optional (normally provided by Linux coreutils), never a prerequisite.
  local _rows=24 _cols=80 _size _start=0 _end _visible _drawn=0 _shown
  if command -v stty >/dev/null 2>&1; then
    _size="$(stty size 2>/dev/null || true)"
    if [[ "$_size" =~ ^([0-9]+)[[:space:]]+([0-9]+)$ ]]; then
      (( BASH_REMATCH[1] > 0 )) && _rows=${BASH_REMATCH[1]}
      (( BASH_REMATCH[2] > 0 )) && _cols=${BASH_REMATCH[2]}
    fi
  fi
  _visible=$(( _rows > 4 ? _rows - 3 : 1 ))
  (( _visible > _count )) && _visible=$_count
  while true; do
    if (( _drawn )); then printf '\033[%dA\r\033[J' "$_drawn"; fi
    if (( _index < _start )); then _start=$_index; fi
    if (( _index >= _start + _visible )); then _start=$(( _index - _visible + 1 )); fi
    _end=$(( _start + _visible ))
    for ((_i=_start; _i<_end; _i++)); do
      _shown="${_labels[_i]}"
      if (( _cols > 4 && ${#_shown} > _cols - 3 )); then _shown="${_shown:0:_cols-3}"; fi
      if (( _i == _index )); then
        printf '%b> %s%b\n' "$GREEN" "$_shown" "$NC"
      else
        printf '  %s\n' "$_shown"
      fi
    done
    _shown='Up/Down: Navigate   Enter: Select   Esc: Back'
    if (( _cols > 2 && ${#_shown} >= _cols )); then _shown='Up/Down Enter Esc'; fi
    printf '%b%s%b\n' "$YELLOW" "$_shown" "$NC"
    _drawn=$(( _visible + 1 ))
    _key="$(ui_read_key)" || return 1
    case "$_key" in
      up) _index=$(( (_index + _count - 1) % _count )) ;;
      down) _index=$(( (_index + 1) % _count )) ;;
      enter) printf -v "$_result" '%s' "${_ids[_index]}"; return 0 ;;
      back) printf -v "$_result" '%s' "${_ids[_back]}"; return 0 ;;
    esac
  done
}

ui_field() {
  local result="$1" label="$2" default="$3" answer
  printf '%b%s [%s]:%b ' "$YELLOW" "$label" "$default" "$NC"
  IFS= read -r answer || return 1
  [[ "$answer" != :back ]] || return 1
  printf -v "$result" '%s' "${answer:-$default}"
}

ui_preview_action() {
  echo_info 'Preview only: this operation is not implemented.'
  printf '%s\n' 'No commands were run and no changes were saved.'
  pause
}

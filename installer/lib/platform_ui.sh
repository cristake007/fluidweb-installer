#!/usr/bin/env bash
# FluidWeb preview presentation, using the existing Admin Kit color/menu helpers.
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
    printf '\033[0m\033[?1049l'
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

ui_field() {
  local result="$1" label="$2" default="$3" answer
  printf '%b%s [%s]:%b ' "$YELLOW" "$label" "$default" "$NC"
  if ! IFS= read -r answer; then
    return 1
  fi
  [[ "$answer" == 0 ]] && return 1
  printf -v "$result" '%s' "${answer:-$default}"
}

ui_preview_action() {
  echo_info 'Preview only: this operation is not implemented.'
  printf '%s\n' 'No commands were run and no changes were saved.'
  pause
}

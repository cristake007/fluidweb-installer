#!/usr/bin/env bash

[[ -n "${__LIB_UI_SH:-}" ]] && return 0
__LIB_UI_SH=1

: "${MENU_BACK_EXIT_CODE:=200}"
export MENU_BACK_EXIT_CODE

ui_term_width() {
  local width="${COLUMNS:-}"
  if [[ -z "$width" || ! "$width" =~ ^[0-9]+$ || "$width" -lt 20 ]]; then
    if command -v tput >/dev/null 2>&1; then
      width="$(tput cols 2>/dev/null || true)"
    fi
  fi
  if [[ -z "$width" || ! "$width" =~ ^[0-9]+$ || "$width" -lt 20 ]]; then
    width=80
  fi
  printf '%s\n' "$width"
}

safe_clear() {
  # Clearing is cosmetic. Never let a missing TERM, a non-interactive output,
  # or a minimal installation prevent the menu from starting.
  [[ -t 1 ]] || return 0
  [[ -n "${TERM:-}" && "${TERM}" != "dumb" ]] || return 0
  command -v clear >/dev/null 2>&1 || return 0
  clear 2>/dev/null || true
}

safe_cmd_output() {
  local fallback="$1"
  shift
  local out
  out="$("$@" 2>/dev/null || true)"
  [[ -n "$out" ]] && printf '%s\n' "$out" || printf '%s\n' "$fallback"
}

pause() {
  echo_info "Press Enter to continue..."
  if [[ ! -t 0 ]]; then
    return 0
  fi
  read -r || true
}

menu_choice_prompt() {
  local prompt="${1:-Enter your choice}"
  local default_choice="${2:-}"

  if [[ -n "$default_choice" ]]; then
    printf "\n%b%s [%s]:%b " "$YELLOW" "$prompt" "$default_choice" "$NC"
  else
    printf "\n%b%s:%b " "$YELLOW" "$prompt" "$NC"
  fi
}

menu_select() {
  local __resultvar="$1"
  local prompt="${2:-Enter your choice}"
  local default_choice="${3:-}"
  shift 3

  local selected entry key label
  while true; do
    for entry in "$@"; do
      IFS='|' read -r key label <<< "$entry"
      echo_note "$key) $label"
    done

    menu_choice_prompt "$prompt" "$default_choice"
    if ! read -r selected; then
      return 1
    fi

    [[ -z "$selected" && -n "$default_choice" ]] && selected="$default_choice"

    for entry in "$@"; do
      IFS='|' read -r key label <<< "$entry"
      if [[ "$selected" == "$key" ]]; then
        printf -v "$__resultvar" '%s' "$selected"
        return 0
      fi
    done

    echo_error "Invalid option. Please try again."
  done
}

return_to_previous_menu() {
  echo_info "Returning to previous menu."
  exit "$MENU_BACK_EXIT_CODE"
}

confirm() {
  local prompt="${1:-Proceed?}"
  local ans

  if [[ ! -t 0 ]]; then
    return 1
  fi

  printf "%s (Y/n): " "$prompt"
  if ! read -r ans; then
    return 1
  fi
  [[ -z "$ans" || "$ans" =~ ^[Yy]$ ]]
}

confirm_or_back() {
  local prompt="${1:-Proceed?}"
  local ans

  if [[ ! -t 0 ]]; then
    return 1
  fi

  while true; do
    printf "%s\n" "$prompt"
    echo
    if ! menu_select ans "Enter your choice" "Y" \
      "Y|Yes" \
      "n|No" \
      "0|Back"; then
      return 1
    fi

    case "$ans" in
      ""|[Yy]) return 0 ;;
      [Nn]) return 1 ;;
      0|[Qq]) return 2 ;;
      *) echo_error "Please enter Y, n, or 0." ;;
    esac
  done
}

menu_confirm() {
  local prompt="${1:-Proceed?}"
  local cancel_msg="${2:-Cancelled.}"
  local rc=0

  confirm_or_back "$prompt" || rc=$?

  case "$rc" in
    0) return 0 ;;
    1)
      echo_info "$cancel_msg"
      exit 0
      ;;
    2)
      return_to_previous_menu
      ;;
    *)
      return "$rc"
      ;;
  esac
}

confirm_skip() {
  local prompt="${1:-Proceed?}"
  local ans

  if [[ ! -t 0 ]]; then
    return 1
  fi

  while true; do
    printf "%s (y=yes / n=no / s=skip): " "$prompt"
    if ! read -r ans; then
      return 1
    fi

    case "$ans" in
      [Yy]) return 0 ;;
      [Nn]) return 1 ;;
      [Ss]) return 2 ;;
      *) echo_error "Please enter y, n, or s." ;;
    esac
  done
}

display_header() {
  local text="$1"
  local width padding hostname_val kernel_val uptime_val last_boot cpu_model cpu_cores
  width="$(ui_term_width)"
  padding=$(( (width - ${#text}) / 2 ))
  (( padding < 0 )) && padding=0

  hostname_val="$(safe_cmd_output "unknown" hostname)"
  kernel_val="$(safe_cmd_output "unknown" uname -r)"
  uptime_val="$(safe_cmd_output "unavailable" uptime -p)"
  last_boot="$(who -b 2>/dev/null | awk '{print $3,$4}' || true)"
  [[ -n "$last_boot" ]] || last_boot="unavailable"
  cpu_model="$(lscpu 2>/dev/null | awk -F: '/Model name/ {sub(/^[[:space:]]+/, "", $2); print $2; exit}' || true)"
  [[ -n "$cpu_model" ]] || cpu_model="unavailable"
  cpu_cores="$(safe_cmd_output "unknown" nproc)"

  printf "\n%${padding}s${GREEN}%s${NC}%${padding}s\n\n" "" "$text" ""
  echo_info "Hostname: ${hostname_val}"
  echo_info "Kernel: ${kernel_val}"
  echo_info "Uptime: ${uptime_val}"
  echo_info "Last Boot: ${last_boot}"
  echo_info "CPU Model: ${cpu_model}"
  echo_info "CPU Cores: ${cpu_cores}"
  printf "%${width}s\n" | tr ' ' '-'
}

#!/usr/bin/env bash
# System requirements inventory page.
# Sourced by admin_menu.sh; do not execute directly.

show_requirement_rows() {
  local report="$1" label status detail color
  while IFS=$'\t' read -r label status detail; do
    case "$label" in
      Bash|Privileges) continue ;;
    esac
    case "$status" in
      OK|FOUND|FREE) color="$GREEN" ;;
      MISSING|UNKNOWN|LISTENING) color="$YELLOW" ;;
      UNSUPPORTED|BUSY|DENIED|UNAVAILABLE) color="$RED" ;;
      *) color="$NC" ;;
    esac
    printf '%-23s %b%-13s%b %s\n' "$label" "$color" "[$status]" "$NC" "$detail"
  done <<< "$report"
}

show_requirement_section() {
  local title="$1" collector="$2"
  printf '%b%s%b\n\n' "$UI_BOLD" "$title" "$NC"
  show_requirement_rows "$("$collector")"
  printf '\n'
}

show_requirements() {
  local choice
  while true; do
    ui_screen 'System Requirements' ''
    show_requirement_section 'System' requirements_collect_system
    show_requirement_section 'Resources' requirements_collect_resources
    show_requirement_section 'Network & Ports' requirements_default_ports
    show_requirement_section 'Host Dependencies' requirements_collect_dependencies
    menu_select choice back 'check|Refresh checks' 'back|Back' || return 0
    [[ "$choice" != back ]] || return 0
  done
}

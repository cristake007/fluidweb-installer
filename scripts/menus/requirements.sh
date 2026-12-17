#!/usr/bin/env bash
# System requirements inventory page.
# Sourced by admin_menu.sh; do not execute directly.

show_requirement_rows() {
  local report="$1" label status detail color
  while IFS=$'\t' read -r label status detail; do
    case "$label" in
      Bash|Privileges) continue ;;
    esac
    # Plain facts about the server need no status tag.
    if [[ "$status" == INFO ]]; then printf '  %-21s %s\n' "$label" "$detail"; continue; fi
    case "$status" in
      OK|FOUND|FREE) color="$GREEN" ;;
      MISSING|UNKNOWN|LISTENING) color="$YELLOW" ;;
      UNSUPPORTED|BUSY|DENIED|UNAVAILABLE) color="$RED" ;;
      *) color="$NC" ;;
    esac
    printf '  %-21s %b%-13s%b %s\n' "$label" "$color" "[$status]" "$NC" "$detail"
  done <<< "$report"
}

show_requirement_section() {
  local title="$1" collector
  shift
  printf '%b%s%b\n' "$UI_BOLD" "$title" "$NC"
  for collector in "$@"; do show_requirement_rows "$("$collector")"; done
  printf '\n'
}

show_requirements() {
  local choice
  while true; do
    ui_screen 'System Requirements' ''
    show_requirement_section 'Required software' requirements_collect_dependencies
    show_requirement_section 'Ports' requirements_default_ports
    show_requirement_section 'System information' requirements_collect_system requirements_collect_resources
    menu_select choice back 'check|Refresh checks' 'back|Back' || return 0
    [[ "$choice" != back ]] || return 0
  done
}

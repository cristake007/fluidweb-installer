#!/usr/bin/env bash
# Root navigation and local Session Log action.
# Sourced by admin_menu.sh; do not execute directly.

# The panel toggle is a local UI action, not navigation.
main_menu_local_action() {
  [[ "$1" == session-toggle ]] || return 1
  ui_session_toggle
}

main() {
  local choice rc installation_notice=''
  local -a session_options=()
  if (( UI_ALTERNATE )); then session_options=('session-toggle|Session log'); fi
  while true; do
    ui_screen 'Installation & Administration' ''
    if [[ -n "$installation_notice" ]]; then
      echo_info "$installation_notice"
      printf '\n'
      installation_notice=''
    fi
    menu_select choice new --on-select main_menu_local_action \
      'new|New installation' 'manage|Manage installations' \
      'requirements|System requirements' 'diagnostics|Diagnostics' "${session_options[@]}" 'back|Exit' || return 0
    case "$choice" in
      new)
        # Capture child status without suppressing errexit inside the child.
        set +e
        run_installation_flow new_installation_flow
        rc=$?
        set -e
        case "$rc" in
          0) ;;
          130) installation_notice='Installation canceled.' ;;
          *) installation_notice="Installation interrupted (exit $rc)." ;;
        esac
        ;;
      manage) manage_installations ;;
      requirements) show_requirements ;;
      diagnostics) show_diagnostics ;;
      back) return 0 ;;
    esac
  done
}

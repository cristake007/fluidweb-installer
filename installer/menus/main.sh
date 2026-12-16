#!/usr/bin/env bash
# Root navigation.
# Sourced by admin_menu.sh; do not execute directly.

main() {
  local choice rc installation_notice=''
  while true; do
    ui_screen 'Installation & Administration' ''
    if [[ -n "$installation_notice" ]]; then
      echo_info "$installation_notice"
      printf '\n'
      installation_notice=''
    fi
    menu_select choice new \
      'new|New installation' 'manage|Manage installations' \
      'requirements|System requirements' 'diagnostics|Diagnostics' 'back|Exit' || return 0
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

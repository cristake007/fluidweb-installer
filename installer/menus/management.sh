#!/usr/bin/env bash
# Instance selection, management actions and clean reinstall confirmation.
# Sourced by admin_menu.sh; do not execute directly.

clean_reinstall_action() {
  local name="$1" directory="$2" environment="$3" confirmation='' error state root
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 0
  ui_screen "Manage / $name / Clean reinstall" ''
  if [[ "$environment" != Development ]] || ! reinstall_check_runtime "$name" "$directory" "$root"; then
    echo_error 'Only verified Development instances can be reinstalled.'
    pause; return 0
  fi
  if ! select_docker_access; then pause; return 0; fi
  if ! state="$(reinstall_check_resources "$name" "$directory" 2>&1)"; then
    echo_error 'Docker resource ownership could not be verified. No changes were made.'
    pause; return 0
  fi
  printf '%-22s %s\n' 'Instance:' "$name" 'Runtime directory:' "$directory" 'Database:' 'PostgreSQL 18.7 (internal)'
  echo_info 'All data in this Development database will be deleted. Installed infrastructure will be recreated.'
  printf '%s\n\n' 'Instance settings, secrets, source files and other projects are preserved.'
  ui_field confirmation "Type $name to confirm" '' || return 0
  if [[ "$confirmation" != "$name" ]]; then
    echo_info 'Clean reinstall canceled.'; pause; return 0
  fi
  ui_progress_init 'Clean reinstall / PostgreSQL' 'Backend'
  ui_progress_update 0 RUNNING
  if ui_progress_capture error 0 database_reinstall "$name" "$directory" "$root" "$confirmation"; then
    ui_progress_update 0 OK
    ui_progress_update 1 RUNNING
    if ui_progress_capture error 1 backend_install "$name" "$directory" "$root"; then
      ui_progress_update 1 OK
      ui_progress_end
      echo_success 'Development PostgreSQL and backend are ready.'
    else
      ui_progress_update 1 FAILED
      ui_progress_end
      echo_error "$error"
    fi
  else
    ui_progress_update 0 FAILED
    ui_progress_end
    echo_error "${error:-Clean reinstall failed. No automatic cleanup was attempted.}"
  fi
  pause
}

instance_lifecycle_action() {
  local action="$1" name="$2" directory="$3" environment="$4" output
  ui_screen "Manage / $name / $action" ''
  if ! select_docker_access; then pause; return 0; fi
  ui_progress_init "$action / Existing infrastructure"
  ui_progress_update 0 RUNNING
  if ui_progress_capture output 0 lifecycle_change "$action" "$name" "$directory" "$environment"; then
    ui_progress_update 0 OK
    ui_progress_end
    echo_success "$action completed for existing containers."
    if [[ -n "$output" ]]; then printf '%s\n' "$output"; fi
  else
    ui_progress_update 0 FAILED
    ui_progress_end
    echo_error "${output:-Lifecycle operation failed. Existing resources were preserved.}"
  fi
  printf '%-18s %s\n' 'Status:' "$(lifecycle_status "$name" "$directory" "$environment")"
  pause
}

instance_action() {
  local action="$1" instance="$2" environment="$3" directory="$4" choice rc
  if [[ "$action" == 'Clean reinstall' ]]; then
    set +e
    run_installation_flow clean_reinstall_action "$instance" "$directory" "$environment"
    rc=$?
    set -e
    if (( rc == 130 )); then echo_info 'Clean reinstall interrupted. Existing state was preserved where possible.'; pause; fi
    return 0
  fi
  case "$action" in
    Start|Stop|Restart)
      instance_lifecycle_action "$action" "$instance" "$directory" "$environment"
      return 0 ;;
  esac
  ui_screen "Manage / $instance / $action"
  case "$action" in
    'View logs') echo_note 'Log viewer is not implemented yet.'; pause; return 0 ;;
    'Configuration')
      printf '%-22s %s\n' 'Instance:' "$instance" 'Environment:' "$environment" \
        'Runtime directory:' "$directory" 'Database:' 'PostgreSQL 18.7 (internal)' \
        'Reverse proxy:' 'Nginx (host)' 'Configuration:' 'No secrets shown'
      pause; return 0 ;;
    'Health check') echo_note 'Instance health check is not implemented yet.'; pause; return 0 ;;
    'Backup & restore')
      menu_select choice back \
        'backup|Create backup (preview)' 'restore|Restore backup (preview)' 'back|Back' || return 0
      if [[ "$choice" != back ]]; then ui_preview_action; fi
      return 0 ;;
    'Uninstall')
      echo_info 'Future destructive operations will require explicit instance identification and confirmation.'
      ;;
  esac
  printf 'Selected operation: %s\nInstance: %s\n\n' "$action" "$instance"
  menu_select choice back 'confirm|Confirm (preview only)' 'back|Cancel' || return 0
  if [[ "$choice" == confirm ]]; then ui_preview_action; fi
}

manage_instance() {
  local instance="$1" environment="$2" directory="$3" choice
  while true; do
    ui_screen 'Manage FluidWeb' ''
    printf '%-18s %s\n' 'Instance:' "$instance" 'Environment:' "$environment" \
      'Status:' "$(lifecycle_status "$instance" "$directory" "$environment")"
    printf '\n'
    menu_select choice start \
      'start|Start' 'stop|Stop' 'restart|Restart' 'logs|View logs' \
      'config|Configuration' 'health|Health check' 'backup|Backup & restore' \
      'update|Update' 'reinstall|Clean reinstall' 'uninstall|Uninstall' 'back|Back' || return 0
    case "$choice" in
      start) instance_action 'Start' "$instance" "$environment" "$directory" ;;
      stop) instance_action 'Stop' "$instance" "$environment" "$directory" ;;
      restart) instance_action 'Restart' "$instance" "$environment" "$directory" ;;
      logs) instance_action 'View logs' "$instance" "$environment" "$directory" ;;
      config) instance_action 'Configuration' "$instance" "$environment" "$directory" ;;
      health) instance_action 'Health check' "$instance" "$environment" "$directory" ;;
      backup) instance_action 'Backup & restore' "$instance" "$environment" "$directory" ;;
      update) instance_action 'Update' "$instance" "$environment" "$directory" ;;
      reinstall) instance_action 'Clean reinstall' "$instance" "$environment" "$directory" ;;
      uninstall) instance_action 'Uninstall' "$instance" "$environment" "$directory" ;;
      back) return 0 ;;
    esac
  done
}

manage_installations() {
  local choice name mode directory report base=/opt/fluidweb
  local -a entries
  while true; do
    ui_screen 'Manage Installations' ''
    entries=()
    report="$(instance_discover "$base")"
    while IFS=$'\t' read -r name mode; do
      [[ -n "$name" ]] || continue
      entries+=("instance:$name|$name ($mode)")
    done <<< "$report"
    if (( ${#entries[@]} == 0 )); then
      printf '%s\n\n' 'No recognized instances in /opt/fluidweb.'
    fi
    entries+=('custom|Select another runtime directory' 'back|Back')
    menu_select choice back "${entries[@]}" || return 0
    case "$choice" in
      back) return 0 ;;
      custom)
        directory=''
        ui_field directory 'Runtime directory' '' || continue
        ;;
      instance:*) directory="$base/${choice#instance:}" ;;
      *) continue ;;
    esac
    if [[ ! "$directory" =~ ^/[a-zA-Z0-9._/-]+$ || ! -d "$directory" || -L "$directory" || ! -O "$directory" || "$(realpath -e -- "$directory" 2>/dev/null)" != "$directory" ]]; then
      echo_error 'Select a canonical runtime directory owned by the current user.'; pause; continue
    fi
    name="$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME)" || { echo_error 'Instance configuration not found.'; pause; continue; }
    mode="$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" || { echo_error 'Invalid instance environment.'; pause; continue; }
    if [[ ! "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ || "${directory##*/}" != "$name" || ( "$mode" != Development && "$mode" != Production ) ]]; then
      echo_error 'Invalid instance identity.'; pause; continue
    fi
    manage_instance "$name" "$mode" "$directory"
  done
}

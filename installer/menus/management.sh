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
  if ! approve_nginx_access; then pause; return 0; fi
  ui_progress_init 'Clean reinstall / PostgreSQL' 'Backend' 'Frontend' 'Nginx virtual host' 'Platform health check'
  ui_progress_update 0 RUNNING
  if ui_progress_capture error 0 database_reinstall "$name" "$directory" "$root" "$confirmation"; then
    ui_progress_update 0 OK
    install_development_application "$name" "$directory" "$root" 1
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

uninstall_action() {
  local name="$1" directory="$2" environment="$3" root ids choice confirmation='' source_confirmation='' error
  local -a uninstall_options=('instance|Uninstall instance only')
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 0
  ui_screen "Manage / $name / Uninstall" ''
  if ! select_docker_access; then pause; return 0; fi
  if [[ -e "/etc/nginx/conf.d/fluidweb-$name.conf" || -L "/etc/nginx/conf.d/fluidweb-$name.conf" ]]; then
    if ! approve_nginx_access 'Approve removal of the instance Nginx vhost.'; then pause; return 0; fi
    ui_screen "Manage / $name / Uninstall" ''
  fi
  if ! ids="$(uninstall_check_instance "$name" "$directory" "$root" "$environment" 2>&1)"; then
    echo_error "${ids:-Instance could not be verified. No changes were made.}"
    pause; return 0
  fi
  printf '%-22s %s\n' 'Instance:' "$name" 'Runtime directory:' "$directory" 'Source checkout:' "$root"
  echo_error 'Uninstall permanently deletes the selected containers, database volume, network, runtime files, secrets and logs.'
  printf '%s\n\n' 'Shared images, Docker, Nginx and host packages are retained.'
  # Shared sources are not part of an individual instance. Offer removal only
  # when the existing checkout safety checks permit it.
  if uninstall_check_checkout "$root" "$directory" "$ids" >/dev/null 2>&1; then
    uninstall_options+=('full|Uninstall instance and source checkout')
  else
    echo_info 'Source checkout will be retained (shared or not eligible for removal).'
    printf '\n'
  fi
  uninstall_options+=('back|Cancel')
  menu_select choice back "${uninstall_options[@]}" || return 0
  [[ "$choice" != back ]] || return 0
  if [[ "$choice" == full ]]; then
    if ! error="$(uninstall_check_checkout "$root" "$directory" "$ids" 2>&1)"; then
      echo_error "${error:-Source checkout cannot be safely removed. No changes were made.}"
      pause; return 0
    fi
    echo_error 'Source deletion includes Git history, local changes and untracked files. Check that no other custom-path installation needs this checkout.'
  fi
  ui_field confirmation "Type $name to confirm" '' || return 0
  [[ "$confirmation" == "$name" ]] || { echo_info 'Uninstall canceled.'; pause; return 0; }
  if [[ "$choice" == full ]]; then
    ui_field source_confirmation "Type the full source path $root to confirm" '' || return 0
    [[ "$source_confirmation" == "$root" ]] || { echo_info 'Uninstall canceled.'; pause; return 0; }
    ui_progress_init 'Uninstall instance' 'Remove source checkout'
  else
    ui_progress_init 'Uninstall instance'
  fi
  ui_progress_update 0 RUNNING
  if ! ui_progress_capture error 0 uninstall_instance "$name" "$directory" "$root" "$environment" "$confirmation"; then
    ui_progress_update 0 FAILED
    ui_progress_end
    echo_error "${error:-Uninstall interrupted. Inspect remaining resources before retrying.}"
    pause; return 0
  fi
  ui_progress_update 0 OK
  if [[ "$choice" == full ]]; then
    ui_progress_update 1 RUNNING
    if ! ui_progress_capture error 1 uninstall_checkout "$root" "$directory" "$source_confirmation"; then
      ui_progress_update 1 FAILED
      ui_progress_end
      echo_error "${error:-Instance removed, but source checkout could not be removed completely.}"
      pause; return 0
    fi
    ui_progress_update 1 OK
    ui_progress_end
    echo_success 'Instance and source checkout removed. Installer will exit.'
    pause
    exit 0
  fi
  ui_progress_end
  echo_success 'Instance removed.'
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
    Uninstall)
      uninstall_action "$instance" "$directory" "$environment"
      return 0 ;;
    Start|Stop|Restart)
      instance_lifecycle_action "$action" "$instance" "$directory" "$environment"
      return 0 ;;
  esac
  if [[ "$action" == 'View logs' ]]; then
    instance_logs_action "$instance" "$directory" "$environment"
    return 0
  fi
  if [[ "$action" == 'Health check' ]]; then
    instance_health_action "$instance" "$directory" "$environment"
    return 0
  fi
  ui_screen "Manage / $instance / $action"
  case "$action" in
    'Backup & restore')
      menu_select choice back \
        'backup|Create backup (preview)' 'restore|Restore backup (preview)' 'back|Back' || return 0
      if [[ "$choice" != back ]]; then ui_preview_action; fi
      return 0 ;;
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
      'health|Health check' 'backup|Backup & restore' \
      'update|Update' 'reinstall|Clean reinstall' 'uninstall|Uninstall' 'back|Back' || return 0
    case "$choice" in
      start) instance_action 'Start' "$instance" "$environment" "$directory" ;;
      stop) instance_action 'Stop' "$instance" "$environment" "$directory" ;;
      restart) instance_action 'Restart' "$instance" "$environment" "$directory" ;;
      logs) instance_action 'View logs' "$instance" "$environment" "$directory" ;;
      health) instance_action 'Health check' "$instance" "$environment" "$directory" ;;
      backup) instance_action 'Backup & restore' "$instance" "$environment" "$directory" ;;
      update) instance_action 'Update' "$instance" "$environment" "$directory" ;;
      reinstall) instance_action 'Clean reinstall' "$instance" "$environment" "$directory" ;;
      uninstall)
        instance_action 'Uninstall' "$instance" "$environment" "$directory"
        [[ -d "$directory" ]] || return 0 ;;
      back) return 0 ;;
    esac
  done
}

manage_installations() {
  local choice name mode directory status
  local -a entries
  while true; do
    ui_screen 'Manage Installations' ''
    entries=()
    for mode in Development Production; do
      name="$(instance_slot_name "$mode")" || return 0
      directory="$(instance_slot_path "$mode")" || return 0
      if [[ ! -e "$directory" && ! -L "$directory" ]]; then
        status='Not installed'
      elif [[ -d "$directory" && ! -L "$directory" && -O "$directory" &&
              "$(realpath -e -- "$directory")" == "$directory" &&
              "$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME 2>/dev/null)" == "$name" &&
              "$(instance_conf_value "$directory/instance.conf" COMPOSE_PROJECT_NAME 2>/dev/null)" == "$name" &&
              "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT 2>/dev/null)" == "$mode" ]]; then
        status='Configured'
        entries+=("$mode|$mode ($name)")
      else
        status='Unavailable / unrecognized configuration'
      fi
      printf '%-18s %s\n' "$mode:" "$status"
    done
    printf '\n'
    entries+=('back|Back')
    menu_select choice back "${entries[@]}" || return 0
    [[ "$choice" != back ]] || return 0
    mode="$choice"
    name="$(instance_slot_name "$mode")" || return 0
    directory="$(instance_slot_path "$mode")" || return 0
    if [[ ! -d "$directory" || -L "$directory" || ! -O "$directory" ||
          "$(realpath -e -- "$directory" 2>/dev/null)" != "$directory" ||
          "$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME 2>/dev/null)" != "$name" ||
          "$(instance_conf_value "$directory/instance.conf" COMPOSE_PROJECT_NAME 2>/dev/null)" != "$name" ||
          "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT 2>/dev/null)" != "$mode" ]]; then
      echo_error 'The selected installation could not be verified.'
      pause; continue
    fi
    manage_instance "$name" "$mode" "$directory"
  done
}

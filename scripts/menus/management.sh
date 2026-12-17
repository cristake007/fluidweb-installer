#!/usr/bin/env bash
# Instance selection, management actions and clean reinstall confirmation.
# Sourced by admin_menu.sh; do not execute directly.

orphan_recovery_action() {
  local name directory root ids confirmation='' choice output
  directory="$(instance_slot_path Development)" || return 0
  name="${directory##*/}"
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 0
  ui_screen "Manage / $name / Orphan recovery" ''
  echo_info 'This operation is only for a Development slot whose instance metadata is missing.'
  if ! select_docker_access 'runtime cleanup, Nginx and backup storage'; then pause; return 0; fi
  if ! ids="$(orphan_preflight "$name" "$directory" "$root" 2>&1)"; then
    echo_error "$ids"; pause; return 0
  fi
  printf '%-22s %s\n' 'Instance:' "$name" 'Runtime directory:' "$directory" 'Database:' 'Verified healthy PostgreSQL'
  printf '\n%s\n' 'The installer will export and verify a database-only archive before removing verified containers, volume, network and managed Nginx configuration.'
  printf '%s\n' 'Residual runtime files are quarantined. Installer checkout and other projects are preserved.'
  echo_error 'The old database volume will be deleted after archive verification. The archive is not a complete Restore bundle; lost configuration and secrets cannot be reconstructed.'
  menu_select choice back 'recover|Release orphan Development slot' 'back|Cancel' || return 0
  [[ "$choice" == recover ]] || return 0
  ui_field confirmation "Type $name to confirm removal of the old Development database" '' || return 0
  [[ "$confirmation" == "$name" ]] || { echo_info 'Recovery canceled.'; pause; return 0; }
  if ! backup_menu_storage "$name"; then pause; return 0; fi
  ui_screen "Manage / $name / Orphan recovery" ''
  if orphan_reset "$name" "$directory" "$root" "$ids" "$confirmation"; then
    echo_success 'Development slot released. Return to New installation.'
  else
    echo_error 'Recovery failed or was interrupted. Existing archive and remaining resources were preserved where possible.'
  fi
  pause
}

clean_reinstall_action() {
  local name="$1" directory="$2" environment="$3" confirmation='' error state root
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 0
  ui_screen "Manage / $name / Clean reinstall" ''
  if [[ "$environment" != Development ]] || ! reinstall_check_runtime "$name" "$directory" "$root"; then
    echo_error 'Only verified Development instances can be reinstalled.'
    pause; return 0
  fi
  if ! select_docker_access Nginx; then pause; return 0; fi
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
  # Resolve the independent checkout before deleting any database data.
  if ! application_prepare "$directory"; then
    echo_error 'Application checkout unavailable. Database was not reset.'
    pause; return 0
  fi
  ui_progress_init 'Clean reinstall / PostgreSQL' 'Backend' 'Frontend' 'Nginx virtual host' 'Platform health check' 'Administrator account'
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

# Production only: continue an unfinished installation from its first
# unfinished stage. Existing database, volume, secrets and instance.conf are kept.
resume_installation_action() {
  local name="$1" directory="$2" environment="$3" root stage error row=0 index operation
  local -a stages=('Database' 'Alpha release image and HTTP/JDBC' 'Nginx HTTP virtual host' 'HTTP application checks' 'Administrator account')
  local -a order=(database image nginx final)
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 0
  ui_screen "Manage / $name / Resume installation" ''
  if [[ "$environment" != Production ]]; then
    echo_error 'Resume installation is available only for Production.'; pause; return 0
  fi
  if production_installation_complete "$directory"; then
    echo_info 'This installation is already complete. Resume is not available.'; pause; return 0
  fi
  if ! select_docker_access Nginx; then pause; return 0; fi
  if ! stage="$(production_resume_stage "$name" "$directory" "$root" 2>&1)"; then
    echo_error "${stage:-Installation state could not be verified. Nothing was changed.}"; pause; return 0
  fi
  printf '%-22s %s
' 'Instance:' "$name" 'Runtime directory:' "$directory" 'Resume from:' "${stages[$(production_stage_index "$stage")]}"
  printf '%s

' 'Existing database, volume, secrets and instance configuration are preserved.'
  ui_progress_init "${stages[@]}"
  for index in 0 1 2 3; do
    if [[ "${order[$index]}" == "$stage" ]]; then row="$index"; break; fi
    ui_progress_update "$index" RUNNING
    ui_progress_update "$index" OK
  done
  for (( index = row; index < 4; index++ )); do
    case "${order[$index]}" in
      database) operation=database_resume ;;
      image) operation=production_resume ;;
      nginx) operation=nginx_install ;;
      final) operation=production_finalize ;;
    esac
    ui_progress_update "$index" RUNNING
    error=''
    if [[ "${order[$index]}" != database ]] &&
       ! production_resume_services "$name" "$directory" "$root" '' "$([[ "${order[$index]}" == image ]] || printf application)" >/dev/null 2>&1; then
      error='Existing containers could not be started. Nothing was deleted or recreated.'
    fi
    if [[ -z "$error" ]] && ui_progress_capture error "$index" "$operation" "$name" "$directory" "$root"; then
      ui_progress_update "$index" OK
    else
      ui_progress_update "$index" FAILED
      ui_progress_end
      echo_error "${error:-Resume stopped at this stage. Runtime and database were preserved.}"
      echo_info 'Fix the cause, then choose Resume installation again.'
      pause; return 0
    fi
  done
  # Create runs again after an interruption; an existing account is kept.
  local admin_rc=0
  install_admin_stage 4 "$name" "$directory" Production || admin_rc=$?
  if (( admin_rc != 0 && admin_rc != 3 )); then
    echo_info 'Runtime and database were preserved. Fix the cause, then choose Resume installation again.'
    pause; return 0
  fi
  ui_progress_end
  production_complete_and_summarize "$name" "$directory" "$admin_rc"
  pause
}

# Only the admin account (BOOT-019). The password is shown once, never stored.
reset_password_action() {
  local name="$1" directory="$2" environment="$3" choice password='' rc=0
  ui_screen "Manage / $name / Reset password" ''
  printf '%-22s %s\n' 'Instance:' "$name" 'Account:' admin
  printf '\n%s\n\n' 'A new password will be generated and all sessions of this account will be closed.'
  menu_select choice back 'confirm|Reset admin password' 'back|Cancel' || return 0
  [[ "$choice" == confirm ]] || return 0
  if ! select_docker_access; then pause; return 0; fi
  password="$(admin_account reset-password "$name" "$directory" "$environment")" || rc=$?
  if (( rc == 4 )); then
    echo_info 'The admin account does not exist on this instance, for example after an update of an older installation.'
    menu_select choice back 'create|Create admin account' 'back|Cancel' || return 0
    [[ "$choice" == create ]] || return 0
    rc=0
    password="$(admin_account create "$name" "$directory" "$environment")" || rc=$?
  fi
  if (( rc == 0 )); then
    printf '\n%s\n' 'Username: admin'
    printf 'Password: %s\n\n' "$password"
    password=''
    echo_info 'The password is shown only once. Copy it now.'
  else
    password=''
    echo_error "$(admin_account_error "$rc" "$directory" "$environment")"
  fi
  pause
}

production_stage_index() {
  case "$1" in database) echo 0 ;; image) echo 1 ;; nginx) echo 2 ;; *) echo 3 ;; esac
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
  local name="$1" directory="$2" environment="$3" root ids choice confirmation='' error
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 0
  ui_screen "Manage / $name / Uninstall" ''
  if ! select_docker_access 'runtime cleanup, Nginx and slot registration'; then pause; return 0; fi
  ui_screen "Manage / $name / Uninstall" ''
  if ! ids="$(uninstall_check_instance "$name" "$directory" "$root" "$environment" 2>&1)"; then
    echo_error "${ids:-Instance could not be verified. No changes were made.}"
    pause; return 0
  fi
  printf '%-11s %s\n' 'Instance:' "$name ($environment)" 'Directory:' "$directory"
  printf '\n'
  echo_error 'Will be permanently deleted:'
  printf '  - %s\n' 'Database, with all its data' 'Custom files, settings, passwords and logs' \
    'Application containers and the Nginx site'
  if [[ -e "$directory/source" || -L "$directory/source" ]]; then
    printf '  - %s\n' 'Application source code, with any changes made on this server'
  fi
  printf '\n'
  echo_success 'Will be kept:'
  printf '  - %s\n' "Backups in $BACKUP_ROOT/$name" \
    'The installer, Docker, Nginx and other projects'
  printf '\n%s\n\n' 'Restore does not accept these backups in a new installation.'
  menu_select choice back 'uninstall|Uninstall' 'back|Cancel' || return 0
  [[ "$choice" == uninstall ]] || return 0
  printf '\n'
  ui_field confirmation "Type $name to uninstall" '' || return 0
  [[ "$confirmation" == "$name" ]] || { echo_info 'Uninstall canceled.'; pause; return 0; }
  printf '\n'
  ui_progress_init 'Uninstall instance'
  ui_progress_update 0 RUNNING
  if ! ui_progress_capture error 0 uninstall_instance "$name" "$directory" "$root" "$environment" "$confirmation"; then
    ui_progress_update 0 FAILED
    ui_progress_end
    echo_error "${error:-Uninstall interrupted. Inspect remaining resources before retrying.}"
    pause; return 0
  fi
  ui_progress_update 0 OK
  ui_progress_end
  echo_success 'Instance removed. Installer retained.'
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
    'Resume installation')
      set +e
      run_installation_flow resume_installation_action "$instance" "$directory" "$environment"
      rc=$?
      set -e
      if (( rc == 130 )); then echo_info 'Resume interrupted. Existing state was preserved.'; pause; fi
      return 0 ;;
    Uninstall)
      uninstall_action "$instance" "$directory" "$environment"
      return 0 ;;
    'Reset password')
      reset_password_action "$instance" "$directory" "$environment"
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
  if [[ "$action" == 'Backup & restore' ]]; then
    instance_backup_action "$instance" "$directory" "$environment"
    return 0
  fi
  if [[ "$action" == Update ]]; then
    instance_update_action "$instance" "$directory" "$environment"
    return 0
  fi
  ui_screen "Manage / $instance / $action"
  printf 'Selected operation: %s\nInstance: %s\n\n' "$action" "$instance"
  menu_select choice back 'confirm|Confirm (preview only)' 'back|Cancel' || return 0
  if [[ "$choice" == confirm ]]; then ui_preview_action; fi
}

manage_instance() {
  local instance="$1" environment="$2" directory="$3" choice
  local -a resume reinstall
  while true; do
    resume=()
    if [[ "$environment" == Production ]] && ! production_installation_complete "$directory"; then
      resume=('resume|Resume installation')
    fi
    # Clean reinstall exists only for Development.
    reinstall=()
    if [[ "$environment" == Development ]]; then reinstall=('reinstall|Clean reinstall'); fi
    ui_screen 'Manage FluidWeb' ''
    printf '%-18s %s\n' 'Instance:' "$instance" 'Environment:' "$environment" \
      'Status:' "$(lifecycle_status "$instance" "$directory" "$environment")"
    printf '\n'
    menu_select choice start "${resume[@]}" \
      'start|Start' 'stop|Stop' 'restart|Restart' 'logs|View logs' \
      'health|Health check' 'backup|Backup & restore' \
      'update|Update' 'password|Reset password' "${reinstall[@]}" 'uninstall|Uninstall' 'back|Back' || return 0
    case "$choice" in
      resume) instance_action 'Resume installation' "$instance" "$environment" "$directory" ;;
      start) instance_action 'Start' "$instance" "$environment" "$directory" ;;
      stop) instance_action 'Stop' "$instance" "$environment" "$directory" ;;
      restart) instance_action 'Restart' "$instance" "$environment" "$directory" ;;
      logs) instance_action 'View logs' "$instance" "$environment" "$directory" ;;
      health) instance_action 'Health check' "$instance" "$environment" "$directory" ;;
      backup) instance_action 'Backup & restore' "$instance" "$environment" "$directory" ;;
      update) instance_action 'Update' "$instance" "$environment" "$directory" ;;
      password) instance_action 'Reset password' "$instance" "$environment" "$directory" ;;
      reinstall) instance_action 'Clean reinstall' "$instance" "$environment" "$directory" ;;
      uninstall)
        instance_action 'Uninstall' "$instance" "$environment" "$directory"
        [[ -d "$directory" ]] || return 0 ;;
      back) return 0 ;;
    esac
  done
}

# Ask for sudo once on entering Manage when Docker needs it. The approval is
# kept valid until the user leaves Manage. Refusing keeps the menu usable;
# the status line then says that approval is required.
manage_docker_approval() {
  local choice access rc=0
  access="$(docker_access_detect)" || rc=$?
  if (( rc == 0 )); then
    if [[ "$access" == sudo ]]; then sudo_keepalive_start || :; fi
    return 0
  fi
  (( rc == 5 )) && [[ -t 0 && -t 1 ]] || return 0
  ui_screen 'Manage Installations / Docker access' ''
  printf '%s\n' "$(docker_access_message 5)" 'Approve once now. The approval stays valid until you leave Manage.'
  printf '\n'
  menu_select choice sudo 'sudo|Approve sudo' 'back|Continue without approval' || return 0
  [[ "$choice" == sudo ]] || return 0
  if sudo -v; then
    sudo_keepalive_start || :
  else
    echo_error 'sudo approval failed. Actions that need Docker will ask again.'
    pause
  fi
}

manage_installations() {
  manage_docker_approval
  manage_installations_menu
  sudo_keepalive_stop
}

manage_installations_menu() {
  local choice name mode directory status
  local -a entries
  while true; do
    ui_screen 'Manage Installations' ''
    entries=()
    for mode in Development Production; do
      directory="$(instance_slot_path "$mode")" || { echo_error 'Runtime slot registry is invalid.'; pause; return 0; }
      name="${directory##*/}"
      if [[ ! -e "$directory" && ! -L "$directory" ]]; then
        status='Runtime directory absent'
        if [[ "$mode" == Development ]]; then entries+=('recover-dev|Inspect / recover orphan Development'); fi
      elif [[ -d "$directory" && ! -L "$directory" && -O "$directory" &&
              "$(realpath -e -- "$directory")" == "$directory" &&
              "$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME 2>/dev/null)" == "$name" &&
              "$(instance_conf_value "$directory/instance.conf" COMPOSE_PROJECT_NAME 2>/dev/null)" == "$name" &&
              "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT 2>/dev/null)" == "$mode" ]]; then
        status='Configured'
        entries+=("$mode|$mode ($name)")
      else
        status='Unavailable / unrecognized configuration'
        if [[ "$mode" == Development ]]; then entries+=('recover-dev|Inspect / recover orphan Development'); fi
      fi
      printf '%-18s %s\n' "$mode:" "$status"
    done
    printf '\n'
    entries+=('back|Back')
    menu_select choice back "${entries[@]}" || return 0
    [[ "$choice" != back ]] || return 0
    if [[ "$choice" == recover-dev ]]; then orphan_recovery_action; continue; fi
    mode="$choice"
    directory="$(instance_slot_path "$mode")" || { echo_error 'Runtime slot registry is invalid.'; pause; return 0; }
    name="${directory##*/}"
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

#!/usr/bin/env bash
# Explicit backup actions, using the existing foreground-operation boundary.

backup_menu_storage() {
  local name="$1"
  if backup_storage "$name" >/dev/null 2>&1; then return 0; fi
  backup_prepare_storage "$name" >/dev/null || {
    echo_error 'Backup storage is unavailable or has unexpected ownership/permissions.'
    return 1
  }
}

# Resolve Docker and any first-use storage privilege in one approval.
backup_select_access() {
  local name="$1" purpose=''
  if ! backup_storage "$name" >/dev/null 2>&1; then purpose='backup storage'; fi
  select_docker_access "$purpose" && backup_menu_storage "$name"
}

backup_list_ids() (
  local name="$1" base path id
  base="$(backup_storage "$name")" || return 0
  shopt -s nullglob
  for path in "$base"/*; do
    id="${path##*/}"
    backup_bundle_path "$name" "$id" >/dev/null 2>&1 || continue
    printf '%s\n' "$id"
  done | LC_ALL=C sort -r
)

backup_select_id() {
  local result="$1" name="$2" action="$3" item path purpose
  local -a entries=()
  ui_screen "Manage / $name / $action" ''
  while IFS= read -r item; do
    [[ -n "$item" ]] || continue
    path="$(backup_bundle_path "$name" "$item")" || continue
    purpose="$(instance_conf_value "$path/manifest.conf" PURPOSE 2>/dev/null)" || purpose=unknown
    case "$purpose" in manual|pre-restore|pre-update) ;; *) purpose=unknown ;; esac
    entries+=("$item|$item ($purpose)")
  done < <(backup_list_ids "$name")
  if (( ${#entries[@]} == 0 )); then
    echo_info 'No backups found.'
    pause; return 1
  fi
  entries+=('back|Back')
  menu_select "$result" back "${entries[@]}" || return 1
}

backup_list_report() {
  local name="$1" item path purpose size count=0
  ui_screen "Manage / $name / List backups" ''
  printf '%s\n\n' "$BACKUP_ROOT/$name"
  printf '%-28s %-13s %s\n' 'Backup ID (UTC)' 'Purpose' 'Size'
  while IFS= read -r item; do
    [[ -n "$item" ]] || continue
    path="$(backup_bundle_path "$name" "$item")" || continue
    purpose="$(instance_conf_value "$path/manifest.conf" PURPOSE 2>/dev/null)" || purpose=unknown
    case "$purpose" in manual|pre-restore|pre-update) ;; *) purpose=unknown ;; esac
    size="$(du -shx -- "$path" 2>/dev/null | cut -f1)" || size=unknown
    printf '%-28s %-13s %s\n' "$item" "$purpose" "$size"
    count=$((count + 1))
  done < <(backup_list_ids "$name")
  printf '\nBackups: %s\n\n' "$count"
  pause
}

backup_run_operation() {
  local action="$1" name="$2" directory="$3" environment="$4" root="$5" id="$6" confirmation="$7" rc=0
  ui_screen "Manage / $name / $action" ''
  case "$action" in
    'Create backup')
      printf '%s\n\n' 'The application stops while the backup is made, then starts again.'
      backup_create "$name" "$directory" "$environment" "$root" || rc=$? ;;
    'Verify backup') backup_verify "$name" "$directory" "$environment" "$id" || rc=$? ;;
    'Restore backup') backup_restore "$name" "$directory" "$environment" "$root" "$id" "$confirmation" || rc=$? ;;
    'Delete backup') backup_delete "$name" "$id" "$confirmation" || rc=$? ;;
    *) return 2 ;;
  esac
  printf '\n'
  if (( rc == 0 )); then
    echo_success "$action: completed."
  else
    echo_error "$action failed. Review the diagnostics above."
    echo_info 'Check instance status before continuing.'
  fi
  pause
  return 0
}

backup_restore_notice() {
  local name="$1" directory="$2" environment="$3" path installed release
  echo_info 'Restore replaces the database and custom files of this instance.'
  if [[ "$environment" == Production ]]; then
    path="$(backup_bundle_path "$name" "$4")" || path=''
    installed="$(production_saved_image "$directory" 2>/dev/null)" || installed=''
    release="$(instance_conf_value "$path/manifest.conf" APPLICATION_RELEASE 2>/dev/null)" || release=''
    printf '\n%-21s %s\n' 'Installed version:' "$(production_release_label "$installed")"
    printf '%-21s %s\n\n' 'Version in backup:' "$(production_release_label "$release")"
    if [[ "$installed" != "$release" ]]; then echo_info 'The application returns to the version in the backup.'; fi
  else
    echo_info 'The application source code is not changed.'
  fi
  echo_error 'Everything entered after this backup will be lost. Passwords return to those in the backup.'
  printf '%s\n' 'To keep the current data too, cancel and use Create backup first.'
}

instance_backup_action() {
  local name="$1" directory="$2" environment="$3" root choice id confirmation action rc
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 0
  while true; do
    ui_screen "Manage / $name / Backup & restore" ''
    printf '%-20s %s\n\n' 'Backup directory:' "$BACKUP_ROOT/$name"
    menu_select choice back 'create|Create backup' 'restore|Restore backup' \
      'list|List backups' 'verify|Verify backup' 'delete|Delete backup' 'back|Back' || return 0
    id=''; confirmation=''
    case "$choice" in
      back) return 0 ;;
      list) backup_list_report "$name"; continue ;;
      create)
        action='Create backup'
        if ! backup_select_access "$name"; then pause; continue; fi ;;
      restore|verify|delete)
        case "$choice" in
          restore) action='Restore backup' ;;
          verify) action='Verify backup' ;;
          delete) action='Delete backup' ;;
        esac
        backup_select_id id "$name" "$action" || continue
        [[ "$id" != back ]] || continue
        if [[ "$choice" == restore ]]; then
          backup_restore_notice "$name" "$directory" "$environment" "$id"
        elif [[ "$choice" == delete ]]; then
          echo_info 'The selected backup will be permanently deleted.'
        fi
        if [[ "$choice" != verify ]]; then
          ui_field confirmation "Type $id to confirm" '' || continue
          [[ "$confirmation" == "$id" ]] || { echo_info 'Canceled.'; pause; continue; }
        fi ;;
    esac
    if [[ "$choice" != delete && "$choice" != create ]] && ! select_docker_access; then pause; continue; fi
    # Keep the operation and its result inside the installer screen.
    set +e
    run_installation_flow backup_run_operation "$action" "$name" "$directory" "$environment" "$root" "$id" "$confirmation"
    rc=$?
    set -e
    if (( rc == 130 )); then
      echo_info 'Operation interrupted. Check instance status before continuing.'
      pause
    elif (( rc != 0 )); then
      echo_error 'Backup operation did not complete.'
      pause
    fi
  done
}

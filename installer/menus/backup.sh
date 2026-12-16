#!/usr/bin/env bash
# Explicit backup actions, using the existing foreground-operation boundary.

backup_menu_storage() {
  local name="$1" choice
  if backup_storage "$name" >/dev/null 2>&1; then return 0; fi
  if (( EUID != 0 )); then
    echo_info "Prepare private backup storage under $BACKUP_ROOT?"
    menu_select choice back 'sudo|Prepare backup storage with sudo' 'back|Cancel' || return 1
    [[ "$choice" == sudo ]] && sudo -v || return 1
  fi
  backup_prepare_storage "$name" >/dev/null || {
    echo_error 'Backup storage is unavailable or has unexpected ownership/permissions.'
    return 1
  }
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
  printf '\n%b%s%b\n' "$CYAN" '============================================================' "$NC"
  ui_header_line "Manage / $name / $action" "$GREEN"
  printf '%b%s%b\n\n' "$CYAN" '============================================================' "$NC"
  case "$action" in
    'Create backup') backup_create "$name" "$directory" "$environment" "$root" || rc=$? ;;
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
    echo_info 'Any completed safety backup is retained. Check instance status before continuing.'
  fi
  pause
  return 0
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
        echo_info 'Running application containers will be stopped temporarily; PostgreSQL remains running.'
        menu_select confirmation back 'confirm|Create backup' 'back|Cancel' || return 0
        [[ "$confirmation" == confirm ]] || continue
        if ! backup_menu_storage "$name"; then pause; continue; fi ;;
      restore|verify|delete)
        case "$choice" in
          restore) action='Restore backup' ;;
          verify) action='Verify backup' ;;
          delete) action='Delete backup' ;;
        esac
        backup_select_id id "$name" "$action" || continue
        [[ "$id" != back ]] || continue
        if [[ "$choice" == restore ]]; then
          echo_info 'Restore replaces the database and custom files of this instance.'
          printf '%s\n' 'Configuration and secrets must match. A safety backup will be created first.'
        elif [[ "$choice" == delete ]]; then
          echo_info 'The selected backup will be permanently deleted.'
        fi
        if [[ "$choice" != verify ]]; then
          ui_field confirmation "Type $id to confirm" '' || continue
          [[ "$confirmation" == "$id" ]] || { echo_info 'Canceled.'; pause; continue; }
        fi ;;
    esac
    if [[ "$choice" != delete ]] && ! select_docker_access; then pause; continue; fi
    if (( UI_ALTERNATE )); then printf '\033[0m\033[?25h\033[?1049l'; fi
    set +e
    run_installation_flow backup_run_operation "$action" "$name" "$directory" "$environment" "$root" "$id" "$confirmation"
    rc=$?
    set -e
    if (( UI_ALTERNATE )); then printf '\033[?1049h\033[0m\033[?25h'; fi
    if (( rc == 130 )); then
      echo_info 'Operation interrupted. Check instance status and any safety backup before continuing.'
      pause
    elif (( rc != 0 )); then
      echo_error 'Backup operation did not complete.'
      pause
    fi
  done
}

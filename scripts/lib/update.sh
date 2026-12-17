#!/usr/bin/env bash
# Development updates: fast-forward only; existing topology. The application
# updates its own database tables at startup.
update_git() {
  application_git "$@"
}

update_checkout_valid() {
  application_checkout_valid "$1"
}

update_revision() {
  update_git "$1" rev-parse --verify "$2^{commit}"
}

update_fetch() {
  update_checkout_valid "$1" || return 1
  GIT_TERMINAL_PROMPT=0 update_git "$1" fetch --no-tags origin refs/heads/dev:refs/remotes/origin/dev >&2 || return 1
  update_revision "$1" refs/remotes/origin/dev
}

# Classify the entire diff, not individual commit messages. Changes to live
# infrastructure/templates require a separate migration contract.
update_scope() {
  local root="$1" old="$2" target="$3" paths path backend=0 frontend=0
  [[ "$old" =~ ^[0-9a-f]{40}$ && "$target" =~ ^[0-9a-f]{40}$ ]] || return 1
  [[ "$old" != "$target" ]] || { printf '%s\n' current; return 0; }
  update_git "$root" merge-base --is-ancestor "$old" "$target" || {
    echo 'Local dev is ahead or divergent; no automatic merge.' >&2; return 1;
  }
  paths="$(update_git "$root" diff --name-only --no-renames "$old" "$target")" || return 1
  while IFS= read -r path; do
    # Root documentation (README.md, CLAUDE.md, ...); nothing builds from it.
    # A case pattern cannot exclude subdirectories, so check it here.
    if [[ "$path" == *.md && "$path" != */* ]]; then continue; fi
    case "$path" in
      '') ;;
      compose.yaml|compose.yml|docker/compose*) echo "Runtime configuration change requires a dedicated upgrade: $path" >&2; return 1 ;;
      backend/*|docker/backend/*) backend=1 ;;
      frontend/*|docker/frontend/*) frontend=1 ;;
      docs/*|LICENSE|.github/*|.gitignore|tests/*) ;;
      # The Production image recipe; Development never builds from it.
      docker/production/*) ;;
      *) echo "Unsupported update path: $path" >&2; return 1 ;;
    esac
  done <<< "$paths"
  if (( backend && frontend )); then printf '%s\n' both
  elif (( backend )); then printf '%s\n' backend
  elif (( frontend )); then printf '%s\n' frontend
  else printf '%s\n' metadata; fi
}

update_worktree_clean() {
  local root="$1" scope="$2" files path
  update_git "$root" diff --quiet --ignore-submodules=none -- || return 1
  update_git "$root" diff --cached --quiet --ignore-submodules=none -- || return 1
  files="$(update_git "$root" ls-files --others --exclude-standard)" || return 1
  while IFS= read -r path; do
    case "$path" in
      '') ;;
      frontend/package.json|frontend/package-lock.json|frontend/angular.json|frontend/tsconfig.json|frontend/tsconfig.app.json|frontend/src/*|frontend/public/*)
        # Native scaffold is currently generated on the host. Preserve it;
        # never merge a frontend release over an unversioned workspace.
        [[ "$scope" == metadata || "$scope" == backend ]] || return 1 ;;
      *) return 1 ;;
    esac
  done <<< "$files"
}

update_history_file() {
  local directory="$1" file="$1/update-history.tsv"
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" ]] || return 1
  if [[ -e "$file" || -L "$file" ]]; then
    [[ -f "$file" && ! -L "$file" && -O "$file" &&
       "$(stat -c '%a:%h' -- "$file")" == 600:1 ]] || return 1
  fi
  printf '%s\n' "$file"
}

update_history_append() (
  umask 077
  local file
  file="$(update_history_file "$1")" || return 1
  shift
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$@" >> "$file"
)

update_check_health() {
  local name="$1" directory="$2" ids db backend frontend domain
  ids="$(lifecycle_verified_ids "$name" "$directory" Development)" || return 1
  [[ "$ids" != absent ]] || return 1
  IFS='|' read -r db backend frontend <<< "$ids"
  [[ -n "$db" && -n "$backend" && -n "$frontend" ]] || return 1
  [[ "$(lifecycle_container_state "$db")" == running\|healthy &&
     "$(lifecycle_container_state "$backend")" == running\|healthy &&
     "$(lifecycle_container_state "$frontend")" == running\|healthy ]] || return 1
  domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)" || return 1
  health_database_query "$db" "$directory" &&
    health_backend_http "$backend" live && health_backend_http "$backend" ready &&
    health_frontend_http "$frontend" && health_nginx_vhost "$name" "$directory" &&
    health_nginx_http "$domain" / angular && health_nginx_http "$domain" /api/health/ready api
}

update_app_preflight() {
  local name="$1" directory="$2" root="$3"
  local installer_root
  installer_root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 1
  reinstall_check_runtime "$name" "$directory" "$installer_root" || return 1
  [[ "$(instance_conf_value "$directory/backend.env" FLUIDWEB_BACKEND_SOURCE)" == "'$root/backend'" &&
     "$(instance_conf_value "$directory/backend.env" FLUIDWEB_BACKEND_BUILD)" == "'$root/docker/backend'" &&
     "$(instance_conf_value "$directory/frontend.env" FLUIDWEB_FRONTEND_ROOT)" == "'$root'" ]] || {
    echo 'Runtime is not bound to this checkout.' >&2; return 1;
  }
  cmp -s -- "$installer_root/scripts/templates/compose/backend.yaml" "$directory/compose.backend.yaml" &&
    cmp -s -- "$installer_root/scripts/templates/compose/frontend.yaml" "$directory/compose.frontend.yaml" &&
    update_check_health "$name" "$directory"
}

update_old_image() {
  local id="$1" tag="$2" actual image
  actual="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{.Config.Image}}' "$id")" || return 1
  [[ "$actual" == "$tag" || "$actual" == "$tag:latest" ]] || return 1
  image="$(backup_image_id "$id")" || return 1
  [[ "$image" =~ ^sha256:[0-9a-f]{64}$ ]] || return 1
  printf '%s\n' "$image"
}

# Called in the update subprocess with the transaction's local variables.
# After an application source switch, never automatically resume a possibly changed schema.
update_recover() {
  local current ids current_db current_backend current_frontend
  current="$(update_revision "$root" HEAD)" || return 1
  if [[ "$current" == "$old" && "$switched" == 0 ]]; then
    if (( quiescing )); then backup_resume || return 1; fi
    return 0
  fi
  [[ "$current" == "$target" && "$(update_git "$root" symbolic-ref --quiet --short HEAD)" == dev ]] || return 1
  if [[ "$scope" != metadata ]]; then
    ids="$(lifecycle_verified_ids "$name" "$directory" Development)" || return 1
    [[ "$ids" != absent ]] || return 1
    IFS='|' read -r current_db current_backend current_frontend <<< "$ids"
    [[ "$current_db" == "$db" && -n "$current_backend" && -n "$current_frontend" ]] || return 1
    lifecycle_stop_service "$current_frontend" Frontend || return 1
    lifecycle_stop_service "$current_backend" Backend || return 1
  fi
  update_worktree_clean "$root" "$scope" || return 1
  update_git "$root" reset --keep "$old" || return 1
  if [[ "$scope" == backend || "$scope" == both ]]; then
    docker_install_command "$DOCKER_ACCESS" image tag "$old_backend_image" "$name-backend:latest" || return 1
    backend_compose "$name" "$directory" "$root" up --no-start --no-deps --no-build --pull never --force-recreate backend || return 1
  fi
  if [[ "$scope" == frontend || "$scope" == both ]]; then
    docker_install_command "$DOCKER_ACCESS" image tag "$old_frontend_image" "$name-frontend:latest" || return 1
    frontend_compose "$name" "$directory" up --no-start --no-deps --no-build --pull never --force-recreate frontend || return 1
  fi
  if [[ "$scope" != metadata ]]; then
    echo 'Previous source and application images restored. Application remains stopped; review the safety backup before Start.' >&2
  fi
}

update_finish() {
  local result="$1" status
  (( completed )) && return 0
  if update_recover; then status=FAILED_RECOVERED
  else
    status=RECOVERY_REQUIRED
    echo 'Automatic recovery incomplete. Inspect the instance and safety backup; do not retry blindly.' >&2
  fi
  update_history_append "$directory" "$status" "$old" "$target" "$scope" "$backup_id" || :
  [[ "$backup_id" == none ]] || printf 'Safety backup: %s\n' "$backup_id" >&2
  return "$result"
}

update_apply() (
  set +x
  umask 077
  local name="$1" directory="$2" root="$3" old="$4" target="$5" approved_scope="$6"
  local scope ids='' db='' backend='' frontend='' safety='' backup_id=none
  local old_backend_image='' old_frontend_image='' resume_backend='' resume_frontend=''
  local quiescing=0 switched=0 completed=0 rc lock file
  instance_slot_validate Development "$name" "$directory" || return 1
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" && "$(realpath -e -- "$directory")" == "$directory" ]] || return 1
  [[ "$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME)" == "$name" &&
     "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" == Development ]] || return 1
  command -v flock >/dev/null || { echo 'flock is required for update locking.' >&2; return 1; }
  file="$directory/update.lock"
  if [[ -e "$file" || -L "$file" ]]; then
    [[ -f "$file" && ! -L "$file" && -O "$file" && "$(stat -c '%a:%h' -- "$file")" == 600:1 ]] || return 1
  fi
  exec {lock}>>"$file" || return 1
  flock -n "$lock" || { echo 'Another update is running.' >&2; return 1; }
  [[ "$root" == "$directory/source" ]] || return 1
  update_checkout_valid "$root" || return 1
  [[ "$(update_revision "$root" HEAD)" == "$old" &&
     "$(update_revision "$root" refs/remotes/origin/dev)" == "$target" ]] || {
    echo 'Revision changed. Check for updates again.' >&2; return 1;
  }
  scope="$(update_scope "$root" "$old" "$target")" || return 1
  [[ "$scope" == "$approved_scope" && "$scope" != current ]] || return 1
  update_worktree_clean "$root" "$scope" || {
    echo 'Local changes or unversioned frontend workspace prevent this update. No files were overwritten.' >&2; return 1;
  }
  if [[ "$scope" != metadata ]]; then
    update_app_preflight "$name" "$directory" "$root" || {
      echo 'Development runtime must be fully provisioned and healthy before application update.' >&2; return 1;
    }
    ids="$(backup_current_ids "$name" "$directory" Development)" || return 1
    IFS='|' read -r db backend frontend <<< "$ids"
    if [[ "$scope" == backend || "$scope" == both ]]; then
      old_backend_image="$(update_old_image "$backend" "$name-backend")" || return 1
    fi
    if [[ "$scope" == frontend || "$scope" == both ]]; then
      old_frontend_image="$(update_old_image "$frontend" "$name-frontend")" || return 1
    fi
    backup_storage "$name" >/dev/null || return 1
  fi
  update_history_append "$directory" STARTED "$old" "$target" "$scope" "$backup_id" || return 1
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  trap 'rc=$?; trap - EXIT; update_finish "$rc" || :; exit "$rc"' EXIT
  if [[ "$scope" != metadata ]]; then
    quiescing=1
    echo 'Stopping application services for a consistent safety backup...'
    backup_quiesce "$backend" "$frontend" || return 1
    safety="$(backup_create_bundle "$name" "$directory" Development "$root" "$db" "$ids" pre-update)" || return 1
    backup_id="$(basename -- "$safety")" || return 1
    update_history_append "$directory" BACKUP_READY "$old" "$target" "$scope" "$backup_id" || return 1
    printf 'Safety backup: %s\n' "$backup_id"
  fi
  echo 'Applying the approved Git revision...'
  update_git "$root" merge --ff-only --no-overwrite-ignore "$target" || return 1
  switched=1
  [[ "$(update_revision "$root" HEAD)" == "$target" ]] || return 1
  if [[ "$scope" == backend || "$scope" == both ]]; then
    echo 'Building and starting Backend...'
    backend_compose "$name" "$directory" "$root" build backend || return 1
    backend_compose "$name" "$directory" "$root" up -d --no-deps --no-build --wait --wait-timeout 600 backend || return 1
  elif [[ "$scope" != metadata ]]; then
    lifecycle_start_service "$backend" Backend 600 || return 1
  fi
  if [[ "$scope" == frontend || "$scope" == both ]]; then
    echo 'Building and starting Frontend...'
    frontend_compose "$name" "$directory" build frontend || return 1
    frontend_compose "$name" "$directory" up -d --no-deps --no-build --wait --wait-timeout 300 frontend || return 1
  elif [[ "$scope" != metadata ]]; then
    lifecycle_start_service "$frontend" Frontend 300 || return 1
  fi
  if [[ "$scope" != metadata ]]; then
    echo 'Checking database, application and Nginx routing...'
    update_check_health "$name" "$directory" || return 1
  fi
  completed=1
  update_history_append "$directory" COMPLETED "$old" "$target" "$scope" "$backup_id" || {
    echo 'Update completed, but history could not be written.' >&2;
  }
  echo 'Application update completed.'
  return 0
)

# Production update (BOOT-020). The new release is downloaded while the old one
# still runs. The application is then stopped, a verified safety backup is made,
# and the new release must pass every check while Nginx refuses users. On failure, the previous release,
# database and custom files come back automatically and the application is
# started again; it stays stopped only when that recovery fails too.
production_release_label() {
  local image="$1" tag digest
  production_image_valid "$image" || { printf '%s\n' unknown; return 0; }
  tag="${image#*/fluidweb:}"; tag="${tag%@*}"
  digest="${image##*sha256:}"
  printf '%s (sha256:%s)\n' "$tag" "${digest:0:12}"
}

production_update_check_health() {
  local name="$1" directory="$2" ids db app frontend
  ids="$(lifecycle_verified_ids "$name" "$directory" Production)" || return 1
  [[ "$ids" != absent ]] || return 1
  IFS='|' read -r db app frontend <<< "$ids"
  [[ -n "$db" && -n "$app" ]] || return 1
  [[ "$(lifecycle_container_state "$db")" == running\|healthy &&
     "$(lifecycle_container_state "$app")" == running\|healthy ]] || return 1
  health_database_query "$db" "$directory" &&
    health_backend_http "$app" ready && health_production_frontend_http "$app" &&
    health_nginx_vhost "$name" "$directory" &&
    platform_production_health_check "$name" "$directory" "$SCRIPT_DIR/.."
}

# Reopen user access: the normal vhost replaces the maintenance copy.
production_update_open_access() {
  (( maintenance )) || return 0
  if nginx_switch_vhost "$name" "$directory" "$directory/nginx-maintenance.conf" "$directory/nginx.conf"; then
    maintenance=0; nginx_check_token=''
    rm -f -- "$directory/nginx-maintenance.conf" || :
    echo 'User access reopened in Nginx.' >&2
    return 0
  fi
  echo "Nginx still refuses the users of this instance. See $directory/nginx.log." >&2
  return 1
}

# Recreate the application container from the image now in production.env.
# Called with the transaction's local variables.
production_update_run_app() {
  production_compose "$name" "$directory" up -d --no-deps --no-build --pull never --force-recreate \
    --wait --wait-timeout 600 fluidweb >> "$log" 2>&1
}

production_update_recover() {
  local ids current_db current_app current_frontend
  if (( switched == 0 )); then
    if [[ -n "$resume_backend" ]]; then
      lifecycle_start_service "$resume_backend" Application 600 || return 1
      echo 'The release was not changed. The application was started again.' >&2
    fi
    return 0
  fi
  echo 'Restoring the previous release, database and custom files...' >&2
  ids="$(lifecycle_verified_ids "$name" "$directory" Production)" || return 1
  [[ "$ids" != absent ]] || return 1
  IFS='|' read -r current_db current_app current_frontend <<< "$ids"
  [[ "$current_db" == "$db" ]] || return 1
  if [[ -n "$current_app" ]]; then lifecycle_stop_service "$current_app" Application || return 1; fi
  production_replace_image "$directory" "$old" || return 1
  printf 'Release image restored: %s\n' "$old" >> "$log" || return 1
  # The safety backup was made with the application stopped; nobody could
  # write data after it, so restoring it loses nothing.
  backup_restore "$name" "$directory" Production "$SCRIPT_DIR/.." "$backup_id" "$backup_id" >> "$log" 2>&1 || return 1
  production_update_run_app || return 1
  production_update_check_health "$name" "$directory" || return 1
  echo 'The previous release and its data were restored. The application is running.' >&2
}

production_update_finish() {
  local result="$1" status ids current_db current_app current_frontend
  (( completed )) && return 0
  if production_update_recover; then
    status=FAILED_RECOVERED
    production_update_open_access || :
  else
    status=RECOVERY_REQUIRED
    if ids="$(lifecycle_verified_ids "$name" "$directory" Production 2>/dev/null)" && [[ "$ids" != absent ]]; then
      IFS='|' read -r current_db current_app current_frontend <<< "$ids"
      if [[ -n "$current_app" ]]; then lifecycle_stop_service "$current_app" Application >/dev/null 2>&1 || :; fi
    fi
    echo 'Automatic recovery failed. The application was left stopped. Do not retry blindly.' >&2
    production_update_open_access || :
  fi
  update_history_append "$directory" "$status" "$old" "$target" production "$backup_id" || :
  [[ "$backup_id" == none ]] || printf 'Safety backup: %s\n' "$backup_id" >&2
  printf 'Log: %s\n' "$log" >&2
  return "$result"
}

production_update_apply() (
  set +x
  umask 077
  local name="$1" directory="$2" target="$3" log="$2/production.log"
  local root old ids='' db='' app='' frontend='' safety='' backup_id=none
  local resume_backend='' resume_frontend='' switched=0 completed=0 rc lock file
  local maintenance=0 nginx_check_token='' token candidate
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 1
  instance_slot_validate Production "$name" "$directory" || return 1
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" && "$(realpath -e -- "$directory")" == "$directory" ]] || return 1
  if ! production_installation_complete "$directory"; then
    echo 'Only a completed installation can be updated. Use Resume installation first.' >&2; return 1
  fi
  production_log_ready "$directory" || { echo 'Production log cannot be verified. Nothing was changed.' >&2; return 1; }
  old="$(production_saved_image "$directory")" || { echo 'Saved release image of this instance is invalid. Nothing was changed.' >&2; return 1; }
  production_image_valid "$target" || return 1
  [[ "$target" != "$old" ]] || { echo 'This release is already installed.' >&2; return 1; }
  command -v flock >/dev/null || { echo 'flock is required for update locking.' >&2; return 1; }
  file="$directory/update.lock"
  if [[ -e "$file" || -L "$file" ]]; then
    [[ -f "$file" && ! -L "$file" && -O "$file" && "$(stat -c '%a:%h' -- "$file")" == 600:1 ]] || return 1
  fi
  exec {lock}>>"$file" || return 1
  flock -n "$lock" || { echo 'Another update is running.' >&2; return 1; }
  if ! reinstall_check_runtime "$name" "$directory" "$root" Production; then
    echo 'Instance configuration could not be verified. Nothing was changed.' >&2; return 1
  fi
  if ! production_update_check_health "$name" "$directory"; then
    echo 'The instance must be running and healthy before an update. Nothing was changed.' >&2; return 1
  fi
  ids="$(backup_current_ids "$name" "$directory" Production)" || return 1
  IFS='|' read -r db app frontend <<< "$ids"
  backup_storage "$name" >/dev/null || { echo 'Backup storage is unavailable. Nothing was changed.' >&2; return 1; }
  token="$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')" || return 1
  candidate="$(mktemp -- "$directory/.nginx-maintenance.XXXXXXXX")" || return 1
  if ! nginx_render_maintenance "$directory" "$token" > "$candidate" ||
     ! mv -fT -- "$candidate" "$directory/nginx-maintenance.conf"; then
    rm -f -- "$candidate"; echo 'Nginx maintenance configuration could not be prepared. Nothing was changed.' >&2; return 1
  fi
  printf '%s\n' "Update $old -> $target: $(date -u +%FT%TZ)" >> "$log" || return 1
  echo 'Downloading the new release...'
  if ! docker_install_command "$DOCKER_ACCESS" pull "$target" >> "$log" 2>&1; then
    echo "New release download failed. Nothing was changed. See $log." >&2; return 1
  fi
  update_history_append "$directory" STARTED "$old" "$target" production "$backup_id" || return 1
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  trap 'rc=$?; trap - EXIT; production_update_finish "$rc" || :; exit "$rc"' EXIT
  # From here until the checks pass, Nginx answers users with 503, so nobody
  # writes data that an automatic rollback would lose.
  echo 'Closing user access in Nginx...'
  nginx_switch_vhost "$name" "$directory" "$directory/nginx.conf" "$directory/nginx-maintenance.conf" || return 1
  maintenance=1; nginx_check_token="$token"
  echo 'Stopping the application for a consistent safety backup...'
  backup_quiesce "$app" '' || return 1
  if ! safety="$(backup_create_bundle "$name" "$directory" Production "$root" "$db" "$ids" pre-update)"; then
    echo 'Safety backup failed.' >&2; return 1
  fi
  backup_id="$(basename -- "$safety")" || return 1
  update_history_append "$directory" BACKUP_READY "$old" "$target" production "$backup_id" || return 1
  printf 'Safety backup: %s\n' "$backup_id"
  switched=1
  production_replace_image "$directory" "$target" || { echo 'Release image could not be saved.' >&2; return 1; }
  printf 'Release image replaced: %s -> %s\n' "$old" "$target" >> "$log" || return 1
  echo 'Starting the new release...'
  production_update_run_app || { echo "The new release did not become ready. See $log." >&2; return 1; }
  echo 'Checking database, application and Nginx routing...'
  production_update_check_health "$name" "$directory" || { echo 'The new release failed its health checks.' >&2; return 1; }
  completed=1
  update_history_append "$directory" COMPLETED "$old" "$target" production "$backup_id" || {
    echo 'Update completed, but history could not be written.' >&2;
  }
  production_update_open_access || return 1
  echo 'Application update completed.'
  return 0
)

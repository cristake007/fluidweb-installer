#!/usr/bin/env bash
# Development updates: fast-forward only; existing topology, no schema migration.
update_git() (
  local root="$1"; shift
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
  git -C "$root" --no-pager "$@"
)

update_checkout_valid() {
  local root="$1" remote
  [[ -d "$root" && ! -L "$root" && -O "$root" &&
     "$(realpath -e -- "$root")" == "$root" &&
     -d "$root/.git" && ! -L "$root/.git" && -O "$root/.git" ]] || return 1
  [[ "$(update_git "$root" rev-parse --show-toplevel)" == "$root" &&
     "$(update_git "$root" symbolic-ref --quiet --short HEAD)" == dev ]] || {
    echo 'Update requires the standalone Development checkout on branch dev.' >&2; return 1;
  }
  remote="$(update_git "$root" remote get-url origin)" || return 1
  case "$remote" in
    https://github.com/cristake007/FluidWeb|https://github.com/cristake007/FluidWeb.git|git@github.com:cristake007/FluidWeb.git|ssh://git@github.com/cristake007/FluidWeb.git) ;;
    *) echo 'Unrecognized origin; update refused.' >&2; return 1 ;;
  esac
  update_git "$root" ls-files --error-unmatch install.sh installer/admin_menu.sh >/dev/null
}

update_revision() {
  update_git "$1" rev-parse --verify "$2^{commit}"
}

update_fetch() {
  update_checkout_valid "$1" || return 1
  update_git "$1" fetch --no-tags origin refs/heads/dev:refs/remotes/origin/dev >&2 || return 1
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
    case "$path" in
      '') ;;
      installer/templates/*|compose.yaml|compose.yml|docker/compose*) echo "Runtime configuration change requires a dedicated upgrade: $path" >&2; return 1 ;;
      backend/*|docker/backend/*) backend=1 ;;
      frontend/*|docker/frontend/*) frontend=1 ;;
      installer/*|install.sh|docs/*|README.md|LICENSE|LICENSE.md|.github/*|.gitignore|tests/*) ;;
      *) echo "Unsupported update path: $path" >&2; return 1 ;;
    esac
  done <<< "$paths"
  if (( backend && frontend )); then printf '%s\n' both
  elif (( backend )); then printf '%s\n' backend
  elif (( frontend )); then printf '%s\n' frontend
  else printf '%s\n' installer; fi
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
        [[ "$scope" == installer || "$scope" == backend ]] || return 1 ;;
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
  reinstall_check_runtime "$name" "$directory" "$root" || return 1
  [[ "$(instance_conf_value "$directory/backend.env" FLUIDWEB_BACKEND_SOURCE)" == "'$root/backend'" &&
     "$(instance_conf_value "$directory/backend.env" FLUIDWEB_BACKEND_BUILD)" == "'$root/docker/backend'" &&
     "$(instance_conf_value "$directory/frontend.env" FLUIDWEB_FRONTEND_ROOT)" == "'$root'" ]] || {
    echo 'Runtime is not bound to this checkout.' >&2; return 1;
  }
  cmp -s -- "$root/installer/templates/compose/backend.yaml" "$directory/compose.backend.yaml" &&
    cmp -s -- "$root/installer/templates/compose/frontend.yaml" "$directory/compose.frontend.yaml" &&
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
# After a source switch, never automatically resume a possibly changed schema.
update_recover() {
  local current ids current_db current_backend current_frontend
  current="$(update_revision "$root" HEAD)" || return 1
  if [[ "$current" == "$old" && "$switched" == 0 ]]; then
    if (( quiescing )); then backup_resume || return 1; fi
    return 0
  fi
  [[ "$current" == "$target" && "$(update_git "$root" symbolic-ref --quiet --short HEAD)" == dev ]] || return 1
  if [[ "$scope" != installer ]]; then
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
  if [[ "$scope" != installer ]]; then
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
  if [[ "$scope" != installer ]]; then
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
  if [[ "$scope" != installer ]]; then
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
  elif [[ "$scope" != installer ]]; then
    lifecycle_start_service "$backend" Backend 600 || return 1
  fi
  if [[ "$scope" == frontend || "$scope" == both ]]; then
    echo 'Building and starting Frontend...'
    frontend_compose "$name" "$directory" build frontend || return 1
    frontend_compose "$name" "$directory" up -d --no-deps --no-build --wait --wait-timeout 300 frontend || return 1
  elif [[ "$scope" != installer ]]; then
    lifecycle_start_service "$frontend" Frontend 300 || return 1
  fi
  if [[ "$scope" != installer ]]; then
    echo 'Checking database, application and Nginx routing...'
    update_check_health "$name" "$directory" || return 1
  fi
  completed=1
  update_history_append "$directory" COMPLETED "$old" "$target" "$scope" "$backup_id" || {
    echo 'Update completed, but history could not be written.' >&2;
  }
  echo 'Update completed. Restart the installer to load the new code.'
  return 0
)

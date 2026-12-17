#!/usr/bin/env bash
# Backup bundles are private, local, and independent of runtime deletion.
BACKUP_ROOT=/opt/fluidweb/backups

backup_storage() {
  local name="$1" path
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ && "$name" != backups ]] || return 1
  instance_trusted_runtime_parent || return 1
  [[ -d "$BACKUP_ROOT" && ! -L "$BACKUP_ROOT" &&
     "$(realpath -e -- "$BACKUP_ROOT")" == "$BACKUP_ROOT" &&
     "$(stat -c '%u:%a' -- "$BACKUP_ROOT")" == 0:755 ]] || return 1
  path="$BACKUP_ROOT/$name"
  [[ -d "$path" && ! -L "$path" && -O "$path" &&
     "$(realpath -e -- "$path")" == "$path" &&
     "$(stat -c %a -- "$path")" == 700 ]] || return 1
  printf '%s\n' "$path"
}

backup_prepare_storage() {
  local name="$1" path="$BACKUP_ROOT/$1" group
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ && "$name" != backups ]] || return 1
  instance_trusted_runtime_parent || return 1
  if [[ ! -e "$BACKUP_ROOT" && ! -L "$BACKUP_ROOT" ]]; then
    host_dependencies_root mkdir -m 755 -- "$BACKUP_ROOT" || return 1
  fi
  [[ -d "$BACKUP_ROOT" && ! -L "$BACKUP_ROOT" &&
     "$(realpath -e -- "$BACKUP_ROOT")" == "$BACKUP_ROOT" &&
     "$(stat -c '%u:%a' -- "$BACKUP_ROOT")" == 0:755 ]] || return 1
  if [[ ! -e "$path" && ! -L "$path" ]]; then
    group="$(id -g)" || return 1
    host_dependencies_root mkdir -m 700 -- "$path" || return 1
    host_dependencies_root chown --no-dereference -- "$EUID:$group" "$path" || return 1
  fi
  backup_storage "$name"
}

backup_id_valid() {
  [[ "$1" =~ ^[0-9]{8}T[0-9]{6}Z-[a-zA-Z0-9]{8}$ ]]
}

backup_bundle_path() {
  local name="$1" id="$2" base path
  backup_id_valid "$id" || return 1
  base="$(backup_storage "$name")" || return 1
  path="$base/$id"
  [[ -d "$path" && ! -L "$path" && -O "$path" &&
     "$(realpath -e -- "$path")" == "$path" &&
     "$(stat -c %a -- "$path")" == 700 ]] || return 1
  printf '%s\n' "$path"
}

# Do not follow links or include special files, hardlinks, other owners or mounts.
backup_safe_tree() {
  local path="$1" invalid
  [[ -d "$path" && ! -L "$path" && -O "$path" &&
     "$(realpath -e -- "$path")" == "$path" ]] || return 1
  uninstall_no_host_mounts "$path" || return 1
  invalid="$(find -P "$path" -xdev \( ! -uid "$EUID" -o \( ! -type d ! -type f \) -o \( -type f -links +1 \) \) -print -quit)" || return 1
  [[ -z "$invalid" ]]
}

backup_checksums() (
  cd -- "$1" || return 1
  local directories
  directories="$(find -P . -xdev -type d -print0 | LC_ALL=C sort -z | sha256sum)" || return 1
  printf 'DIRECTORIES %s\n' "$directories"
  find -P . -xdev -type f ! -path './SHA256SUMS' -print0 |
    LC_ALL=C sort -z | xargs -0 -r sha256sum --
)

backup_verify_files() {
  local name="$1" environment="$2" path="$3" actual expected file
  backup_safe_tree "$path" || return 1
  for file in manifest.conf SHA256SUMS database.dump config/instance.conf config/compose.yaml \
      config/secrets/database-password config/secrets/postgres-admin-password config/secrets/app-secret; do
    [[ -f "$path/$file" && -O "$path/$file" && ! -L "$path/$file" ]] || return 1
  done
  if [[ "$environment" == Production && -f "$path/config/compose.production.yaml" ]]; then
    for file in config/production.env config/secrets/production-database-password; do
      [[ -f "$path/$file" && ! -L "$path/$file" ]] || return 1
    done
  fi
  [[ -d "$path/custom" && -s "$path/database.dump" &&
     "$(instance_conf_value "$path/manifest.conf" FORMAT_VERSION)" == 1 &&
     "$(instance_conf_value "$path/manifest.conf" INSTANCE_NAME)" == "$name" &&
     "$(instance_conf_value "$path/manifest.conf" ENVIRONMENT)" == "$environment" &&
     "$(instance_conf_value "$path/config/instance.conf" INSTANCE_NAME)" == "$name" &&
     "$(instance_conf_value "$path/config/instance.conf" ENVIRONMENT)" == "$environment" ]] || return 1
  expected="$(cat -- "$path/SHA256SUMS")" || return 1
  actual="$(backup_checksums "$path")" || return 1
  [[ -n "$expected" && "$actual" == "$expected" ]]
}

backup_verify_dump() {
  local db="$1" dump="$2"
  # Read archive contents without executing the SQL.
  docker_install_command "$DOCKER_ACCESS" exec -i --user postgres "$db" \
    pg_restore --list < "$dump" >/dev/null 2>&1 || return 1
  docker_install_command "$DOCKER_ACCESS" exec -i --user postgres "$db" \
    pg_restore --exit-on-error --file=/dev/null < "$dump" >/dev/null 2>&1
}

backup_current_ids() {
  local name="$1" directory="$2" environment="$3" ids db backend frontend
  instance_slot_validate "$environment" "$name" "$directory" || return 1
  ids="$(lifecycle_verified_ids "$name" "$directory" "$environment")" || return 1
  [[ "$ids" != absent ]] || return 1
  IFS='|' read -r db backend frontend <<< "$ids"
  [[ "$db" =~ ^[0-9a-f]{64}$ && "$(lifecycle_container_state "$db")" == running\|healthy ]] || {
    echo 'Start the instance database before this operation.' >&2; return 1;
  }
  printf '%s\n' "$ids"
}

backup_image_id() {
  docker_install_command "$DOCKER_ACCESS" container inspect --format '{{.Image}}' "$1"
}

backup_custom_ready() {
  local directory="$1" allowed="$2" path="$1/custom"
  if [[ ! -e "$path" && ! -L "$path" ]]; then
    mkdir -m 700 -- "$path" || return 1
  fi
  backup_safe_tree "$path" || return 1
  [[ "$(stat -c %a -- "$path")" == 700 ]] || return 1
  uninstall_no_other_container_mounts "$path" "$allowed"
}

# These two variables are local to the caller's operation subshell.
backup_quiesce() {
  local backend="$1" frontend="$2" id state
  for id in "$frontend" "$backend"; do
    [[ -n "$id" ]] || continue
    state="$(lifecycle_container_state "$id")" || return 1
    case "$state" in
      running\|*)
        if [[ "$id" == "$backend" ]]; then resume_backend="$id"; else resume_frontend="$id"; fi
        lifecycle_stop_service "$id" Application || return 1 ;;
      exited\|*|created\|*) ;;
      *) echo 'Application is in a transitional state; backup refused.' >&2; return 1 ;;
    esac
  done
}

backup_resume() {
  local rc=0
  if [[ -n "$resume_backend" ]]; then lifecycle_start_service "$resume_backend" Backend 600 || rc=1; fi
  if [[ -n "$resume_frontend" && "$rc" == 0 ]]; then lifecycle_start_service "$resume_frontend" Frontend 300 || rc=1; fi
  return "$rc"
}

backup_copy_config() {
  local directory="$1" destination="$2" file
  mkdir -m 700 -- "$destination" "$destination/secrets" || return 1
  for file in instance.conf compose.yaml .env compose.backend.yaml backend.env compose.frontend.yaml frontend.env compose.production.yaml production.env nginx.conf; do
    [[ -e "$directory/$file" || -L "$directory/$file" ]] || continue
    [[ -f "$directory/$file" && ! -L "$directory/$file" && -O "$directory/$file" ]] || return 1
    cp -- "$directory/$file" "$destination/$file" || return 1
    chmod 600 -- "$destination/$file" || return 1
  done
  [[ -d "$directory/secrets" && ! -L "$directory/secrets" && -O "$directory/secrets" ]] || return 1
  for file in database-password postgres-admin-password app-secret; do
    [[ -f "$directory/secrets/$file" && ! -L "$directory/secrets/$file" &&
       -O "$directory/secrets/$file" && "$(stat -c %a -- "$directory/secrets/$file")" == 600 ]] || return 1
    cp -- "$directory/secrets/$file" "$destination/secrets/$file" || return 1
    chmod 600 -- "$destination/secrets/$file" || return 1
  done
  if [[ -f "$directory/secrets/production-database-password" ]]; then
    cp -- "$directory/secrets/production-database-password" "$destination/secrets/production-database-password" || return 1
    chmod 600 -- "$destination/secrets/production-database-password" || return 1
  fi
}

backup_create_bundle() (
  set +x
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  umask 077
  local name="$1" directory="$2" environment="$3" root="$4" db="$5" allowed="$6" purpose="$7"
  local base stage='' id stamp revision=none dirty=unknown image changes release=not-provisioned
  base="$(backup_storage "$name")" || return 1
  backup_custom_ready "$directory" "$allowed" || { echo 'Custom directory cannot be verified.' >&2; return 1; }
  stage="$(mktemp -d "$base/.partial.XXXXXXXX")" || return 1
  trap 'if [[ -n "$stage" ]]; then rm -rf --one-file-system -- "$stage"; fi' EXIT
  stamp="$(date -u +%Y%m%dT%H%M%SZ)" || return 1
  id="$stamp-${stage##*.}"
  backup_id_valid "$id" || return 1
  image="$(backup_image_id "$db")" || return 1
  [[ "$image" =~ ^sha256:[0-9a-f]{64}$ ]] || return 1
  if [[ "$environment" == Development ]]; then
    release=development-source
    local source_root
    if source_root="$(application_source "$directory" 2>/dev/null)" &&
       [[ "$(instance_conf_value "$directory/backend.env" FLUIDWEB_BACKEND_SOURCE 2>/dev/null)" == "'$source_root/backend'" ]]; then
      revision="$(application_git "$source_root" rev-parse HEAD 2>/dev/null)" || revision=unknown
    else
      source_root=''; revision=unknown
    fi
    if [[ -n "$source_root" ]] && changes="$(application_git "$source_root" status --porcelain 2>/dev/null)"; then
      if [[ -n "$changes" ]]; then dirty=yes; else dirty=no; fi
    fi
  fi
  if [[ "$environment" == Production && -f "$directory/production.env" ]]; then
    release="$(production_saved_image "$directory")" || { echo 'Saved release image of this instance is invalid.' >&2; return 1; }
  fi
  echo 'Creating PostgreSQL dump...' >&2
  docker_install_command "$DOCKER_ACCESS" exec --user postgres "$db" \
    pg_dump --format=custom --lock-wait-timeout=10000 --dbname=fluidweb > "$stage/database.dump" || return 1
  backup_copy_config "$directory" "$stage/config" || return 1
  cp -a -- "$directory/custom" "$stage/custom" || return 1
  chmod 700 -- "$stage/custom" || return 1
  printf '%s\n' 'FORMAT_VERSION=1' "INSTANCE_NAME=$name" "ENVIRONMENT=$environment" \
    "CREATED_AT=$stamp" "PURPOSE=$purpose" "SOURCE_REVISION=$revision" "SOURCE_DIRTY=$dirty" \
    "DATABASE_IMAGE=$image" "APPLICATION_RELEASE=$release" > "$stage/manifest.conf" || return 1
  backup_safe_tree "$stage" || return 1
  backup_checksums "$stage" > "$stage/SHA256SUMS" || return 1
  echo 'Verifying backup files and PostgreSQL archive...' >&2
  backup_verify_files "$name" "$environment" "$stage" || return 1
  backup_verify_dump "$db" "$stage/database.dump" || return 1
  [[ ! -e "$base/$id" && ! -L "$base/$id" ]] || return 1
  mv -T -- "$stage" "$base/$id" || return 1
  stage=''
  printf '%s\n' "$base/$id"
)

backup_create() (
  set +x
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  local name="$1" directory="$2" environment="$3" root="$4"
  local ids db backend frontend resume_backend='' resume_frontend='' rc
  ids="$(backup_current_ids "$name" "$directory" "$environment")" || return 1
  IFS='|' read -r db backend frontend <<< "$ids"
  trap 'rc=$?; trap - EXIT; backup_resume || rc=1; exit "$rc"' EXIT
  backup_quiesce "$backend" "$frontend" || return 1
  backup_create_bundle "$name" "$directory" "$environment" "$root" "$db" "$ids" manual
)

backup_verify() {
  local name="$1" directory="$2" environment="$3" id="$4" path ids db backend frontend
  path="$(backup_bundle_path "$name" "$id")" || return 1
  backup_verify_files "$name" "$environment" "$path" || {
    echo 'File integrity or manifest verification failed.' >&2; return 1;
  }
  ids="$(backup_current_ids "$name" "$directory" "$environment")" || return 1
  IFS='|' read -r db backend frontend <<< "$ids"
  backup_verify_dump "$db" "$path/database.dump" || {
    echo 'PostgreSQL archive verification failed.' >&2; return 1;
  }
}

# Restore brings back data and, in Production, the release it was made with. The
# instance keeps its own address, ports and passwords: the dump contains none of
# them, so a backup also fits a reinstalled instance.
# Sets backup_restore's installed and release; both stay empty in Development.
backup_restore_compatible() {
  local directory="$1" path="$2" db="$3" environment="$4"
  if [[ "$(backup_image_id "$db")" != "$(instance_conf_value "$path/manifest.conf" DATABASE_IMAGE)" ]]; then
    echo 'This backup was made with another PostgreSQL image. Restore refused.' >&2; return 1
  fi
  [[ "$environment" == Production ]] || return 0
  installed="$(production_saved_image "$directory")" || {
    echo 'Finish the installation before restoring a backup.' >&2; return 1;
  }
  release="$(instance_conf_value "$path/manifest.conf" APPLICATION_RELEASE)" || release=''
  production_image_valid "$release" || {
    echo 'This backup does not name a valid application version. Restore refused.' >&2; return 1;
  }
}

# Start the application on the restored data, with the release of the backup.
# The container is recreated only for another release. A stopped application is
# started for the check and then stopped again.
backup_restore_start() {
  local image="$1" ids _db app _frontend
  # A bare return in an EXIT trap reports the status from before the trap.
  if [[ "$release" == "$installed" ]]; then backup_resume; return "$?"; fi
  production_replace_image "$directory" "$image" || return 1
  production_update_run_app || { echo "The application did not become ready. See $log." >&2; return 1; }
  if [[ -z "$resume_backend" ]]; then
    ids="$(lifecycle_verified_ids "$name" "$directory" Production)" || return 1
    IFS='|' read -r _db app _frontend <<< "$ids"
    lifecycle_stop_service "$app" Application || return 1
  fi
}

backup_psql_admin() {
  docker_install_command "$DOCKER_ACCESS" exec -i --user postgres "$1" \
    psql -X -q -v ON_ERROR_STOP=1 -U postgres -d postgres
}

# The previous database and custom files are set aside until the restored ones
# are verified. Put them back after a failure. Uses backup_restore's variables.
backup_restore_revert() {
  local id state ids _db app="$resume_backend" _frontend
  # The container was recreated if the backup has another release.
  if [[ "$release" != "$installed" ]]; then
    ids="$(lifecycle_verified_ids "$name" "$directory" Production)" || return 1
    IFS='|' read -r _db app _frontend <<< "$ids"
  fi
  # An open connection would block the rename.
  for id in "$resume_frontend" "$app"; do
    [[ -n "$id" ]] || continue
    state="$(lifecycle_container_state "$id")" || return 1
    case "$state" in
      exited\|*|created\|*) ;;
      *) lifecycle_stop_service "$id" Application || return 1 ;;
    esac
  done
  # Renaming is transactional: it fails as a whole if the old database is gone.
  backup_psql_admin "$db" <<SQL || return 1
BEGIN;
ALTER DATABASE fluidweb RENAME TO $tempdb;
ALTER DATABASE $olddb RENAME TO fluidweb;
COMMIT;
SQL
  if [[ -d "$stage/old-custom" ]]; then
    if [[ -d "$directory/custom" ]]; then mv -T -- "$directory/custom" "$stage/new-custom" || return 1; fi
    mv -T -- "$stage/old-custom" "$directory/custom" || return 1
  fi
  health_database_query "$db" "$directory" || return 1
  docker_install_command "$DOCKER_ACCESS" exec --user postgres "$db" dropdb --if-exists "$tempdb" >/dev/null 2>&1 || :
  rm -rf --one-file-system -- "$stage" || :
}

# Runs on every exit of backup_restore and uses its variables.
backup_restore_finish() {
  if (( swapped == 0 && switching == 0 )); then
    if (( temp_created )); then
      docker_install_command "$DOCKER_ACCESS" exec --user postgres "$db" dropdb --if-exists "$tempdb" >/dev/null 2>&1 || :
    fi
    if [[ -n "$stage" ]]; then rm -rf --one-file-system -- "$stage" || :; fi
    backup_resume || rc=1
    echo 'Restore did not complete. The current data was not changed.' >&2
  elif (( completed )); then
    return 0
  elif (( swapped )) && backup_restore_revert; then
    echo 'Restore did not complete. The previous data was put back.' >&2
    backup_restore_start "$installed" || rc=1
  else
    echo 'Database switch incomplete or unconfirmed. Application remains stopped. Nothing was deleted.' >&2
    echo "Previous database name: $olddb. Staging database name: $tempdb. Recovery directory: $stage" >&2
  fi
}

# No backup is created here: the current data is replaced, as the menu states.
# Until the restored data is verified, a failure puts the current data back.
backup_restore() (
  set +x
  trap 'exit 130' INT
  trap 'exit 143' TERM
  trap 'exit 129' HUP
  umask 077
  local name="$1" directory="$2" environment="$3" root="$4" id="$5" confirmation="$6"
  local path ids db backend frontend stage='' tempdb='' olddb='' suffix
  local resume_backend='' resume_frontend='' rc swapped=0 completed=0 temp_created=0 switching=0
  local installed='' release='' log="$2/production.log"
  [[ "$confirmation" == "$id" ]] || return 1
  path="$(backup_bundle_path "$name" "$id")" || return 1
  backup_verify_files "$name" "$environment" "$path" || return 1
  ids="$(backup_current_ids "$name" "$directory" "$environment")" || return 1
  IFS='|' read -r db backend frontend <<< "$ids"
  backup_verify_dump "$db" "$path/database.dump" || return 1
  backup_restore_compatible "$directory" "$path" "$db" "$environment" || return 1
  backup_custom_ready "$directory" "$ids" || return 1
  if [[ "$release" != "$installed" ]]; then
    [[ -n "$backend" ]] || { echo 'The application is not installed. Restore refused.' >&2; return 1; }
    production_log_ready "$directory" || return 1
    printf 'Downloading application version %s...\n' "$(production_release_label "$release")"
    docker_install_command "$DOCKER_ACCESS" pull "$release" >> "$log" 2>&1 || {
      echo "The application version of this backup could not be downloaded. Nothing was changed. See $log." >&2; return 1;
    }
  fi
  trap 'rc=$?; trap - EXIT; backup_restore_finish; exit "$rc"' EXIT
  backup_quiesce "$backend" "$frontend" || return 1
  stage="$(mktemp -d "$directory/.restore.XXXXXXXX")" || return 1
  suffix="${stage##*.}"
  [[ "$suffix" =~ ^[a-zA-Z0-9]{8}$ ]] || return 1
  suffix="${suffix,,}"
  tempdb="fluidweb_restore_$suffix"
  olddb="fluidweb_previous_$suffix"
  cp -a -- "$path/custom" "$stage/new-custom" || return 1
  backup_safe_tree "$stage/new-custom" || return 1
  echo 'Restoring into temporary PostgreSQL database...'
  docker_install_command "$DOCKER_ACCESS" exec --user postgres "$db" \
    createdb --template=template0 --owner=fluidweb "$tempdb" || return 1
  temp_created=1
  docker_install_command "$DOCKER_ACCESS" exec -i --user postgres "$db" \
    pg_restore --exit-on-error --single-transaction --dbname="$tempdb" < "$path/database.dump" || return 1
  # Treat an ambiguous switch conservatively: retain both databases and do not
  # restart application services automatically.
  switching=1
  if ! backup_psql_admin "$db" <<SQL
BEGIN;
ALTER DATABASE fluidweb RENAME TO $olddb;
ALTER DATABASE $tempdb RENAME TO fluidweb;
COMMIT;
SQL
  then return 1; fi
  swapped=1
  switching=0
  mv -T -- "$directory/custom" "$stage/old-custom" || return 1
  mv -T -- "$stage/new-custom" "$directory/custom" || return 1
  if ! health_database_query "$db" "$directory"; then
    echo 'Restored database connection could not be verified.' >&2; return 1
  fi
  # The previous data is removed only after the application runs on the restored data.
  if ! backup_restore_start "$release"; then
    echo 'The application did not start with the restored data.' >&2; return 1
  fi
  completed=1
  if [[ "$release" != "$installed" ]]; then
    printf 'Application version: %s\n' "$(production_release_label "$release")"
    update_history_append "$directory" RESTORED "$installed" "$release" production "$id" || :
  fi
  docker_install_command "$DOCKER_ACCESS" exec --user postgres "$db" dropdb "$olddb" ||
    echo "The previous database could not be removed: $olddb" >&2
  rm -rf --one-file-system -- "$stage" ||
    echo "Temporary files could not be removed: $stage" >&2
  echo 'Database and custom files restored.'
)

backup_delete() {
  local name="$1" id="$2" confirmation="$3" path
  [[ "$confirmation" == "$id" ]] || return 1
  path="$(backup_bundle_path "$name" "$id")" || return 1
  backup_safe_tree "$path" || return 1
  rm -rf --one-file-system -- "$path" || return 1
  [[ ! -e "$path" && ! -L "$path" ]]
}

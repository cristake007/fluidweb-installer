#!/usr/bin/env bash
# Explicit recovery for Development with lost instance.conf. Never adopt it,
# fabricate credentials or silently delete a database. Preserve residual files.
orphan_preflight() {
  local name="$1" directory="$2" root="$3" ids db backend frontend file
  instance_slot_validate Development "$name" "$directory" || return 1
  instance_trusted_runtime_parent || return 1
  [[ ! -L "$directory" ]] || return 1
  if [[ -e "$directory" ]]; then
    [[ -d "$directory" && "$(realpath -e -- "$directory")" == "$directory" ]] || return 1
    # A configured slot belongs to normal lifecycle, not orphan recovery.
    [[ ! -e "$directory/instance.conf" && ! -L "$directory/instance.conf" ]] || return 1
    # Missing metadata in a non-readable directory cannot be established.
    [[ -r "$directory" && -x "$directory" ]] || return 1
    if [[ "$directory" != "/opt/fluidweb/$name" ]]; then
      [[ -O "$directory" && -w "${directory%/*}" && -x "${directory%/*}" ]] || {
        echo 'Custom orphan runtime requires an operator-owned directory and writable parent.' >&2; return 1;
      }
    fi
  fi
  [[ "$directory" != "$root" && "$root" != "$directory/"* && "$directory" != "$root/"* ]] || return 1
  ids="$(reinstall_check_resources "$name" "$directory" orphan)" || {
    echo 'Cannot verify orphan Docker resource identity, network and database volume.' >&2; return 1;
  }
  [[ "$ids" != absent ]] || { echo 'No complete orphan database project was found.' >&2; return 1; }
  IFS='|' read -r db backend frontend <<< "$ids"
  [[ "$db" =~ ^[0-9a-f]{64}$ && "$(lifecycle_container_state "$db")" == running\|healthy ]] || {
    echo 'A healthy existing database is required to preserve its contents.' >&2; return 1;
  }
  [[ "$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{.Config.Image}}' "$db")" == postgres:18.7-trixie ]] || return 1
  uninstall_no_host_mounts "$directory" || return 1
  uninstall_no_other_container_mounts "$directory" "$ids" || return 1
  printf '%s\n' "$ids"
}

# Match the entire installed Nginx file to the current managed template, not
# just a filename or marker. Save an exact copy for the existing remove helper.
orphan_nginx_snapshot() {
  local name="$1" root="$2" snapshot="$3" file="/etc/nginx/conf.d/fluidweb-$1.conf"
  local domain frontend backend access_rules=''
  [[ -e "$file" || -L "$file" ]] || return 0
  [[ -d /etc/nginx/conf.d && ! -L /etc/nginx/conf.d && -f "$file" && ! -L "$file" &&
     "$(stat -c '%u' -- "$file")" == 0 ]] || return 1
  domain="$(sed -n 's/^    server_name \([^;]*\);$/\1/p' "$file")" || return 1
  valid_instance_host Development "$domain" || return 1
  backend="$(sed -n 's/^        proxy_pass http:\/\/127\.0\.0\.1:\([0-9]*\);$/\1/p' "$file" | sed -n '1p')" || return 1
  frontend="$(sed -n 's/^        proxy_pass http:\/\/127\.0\.0\.1:\([0-9]*\);$/\1/p' "$file" | sed -n '2p')" || return 1
  [[ "$frontend" =~ ^[1-9][0-9]{0,4}$ && "$backend" =~ ^[1-9][0-9]{0,4}$ ]] || return 1
  (( frontend >= 1024 && frontend <= 65535 && backend >= 1024 && backend <= 65535 && frontend != backend )) || return 1
  if instance_is_local_host "$domain"; then access_rules='allow 127.0.0.1; allow ::1; deny all;'; fi
  sed -e "s/__ACCESS_RULES__/$access_rules/g" -e "s/__FLUIDWEB_INSTANCE__/$name/g" -e "s/__FLUIDWEB_DOMAIN__/$domain/g" \
      -e "s/__FRONTEND_PORT__/$frontend/g" -e "s/__BACKEND_PORT__/$backend/g" \
      "$root/scripts/templates/nginx/fluidweb.conf.template" > "$snapshot/nginx.conf" || return 1
  cmp -s -- "$file" "$snapshot/nginx.conf" || {
    echo 'Existing Nginx configuration is not the recognized managed template.' >&2; return 1;
  }
  uninstall_check_nginx "$name" "$snapshot"
}

orphan_reset() (
  set +x
  umask 077
  local name="$1" directory="$2" root="$3" approved_ids="$4" confirmation="$5"
  local ids db backend frontend base archive quarantine='' id
  [[ "$confirmation" == "$name" ]] || return 1
  ids="$(orphan_preflight "$name" "$directory" "$root")" || return 1
  [[ "$ids" == "$approved_ids" ]] || return 1
  IFS='|' read -r db backend frontend <<< "$ids"
  base="$(backup_storage "$name")" || return 1
  archive="$(mktemp -d "$base/orphan-recovery.XXXXXXXX")" || return 1
  printf 'Recovery archive: %s\n' "$archive"
  orphan_nginx_snapshot "$name" "$root" "$archive" || {
    echo 'Cannot verify Nginx ownership. No resources removed.' >&2; return 1;
  }
  echo 'Stopping remaining application containers for a consistent dump...'
  for id in "$frontend" "$backend"; do
    [[ -z "$id" ]] || lifecycle_stop_service "$id" Application || return 1
  done
  echo 'Exporting and verifying the existing PostgreSQL database...'
  docker_install_command "$DOCKER_ACCESS" exec --user postgres "$db" \
    pg_dump --format=custom --lock-wait-timeout=10000 --dbname=fluidweb > "$archive/database.dump" || return 1
  [[ -s "$archive/database.dump" ]] && backup_verify_dump "$db" "$archive/database.dump" || {
    echo 'Database archive verification failed. No Docker resources removed.' >&2; return 1;
  }
  (cd -- "$archive" && sha256sum -- database.dump > SHA256SUMS && sha256sum -c SHA256SUMS) || return 1
  printf '%s\n' "INSTANCE_NAME=$name" "CREATED_AT=$(date -u +%FT%TZ)" \
    'PURPOSE=orphan-recovery' 'FORMAT=database-only' > "$archive/recovery.conf" || return 1
  # The dump is not a normal restorable bundle because the original secrets
  # and instance metadata are missing. Retain the archive even on failure.
  [[ "$(orphan_preflight "$name" "$directory" "$root")" == "$ids" ]] || return 1
  uninstall_remove_nginx "$name" "$archive" || return 1
  for id in "$frontend" "$backend" "$db"; do
    [[ -n "$id" ]] || continue
    lifecycle_stop_service "$id" Application || return 1
    docker_install_command "$DOCKER_ACCESS" container rm "$id" || return 1
  done
  docker_install_command "$DOCKER_ACCESS" volume rm "${name}_db-data" || return 1
  docker_install_command "$DOCKER_ACCESS" network rm "${name}_default" || return 1
  database_check_project "$name" || return 1
  uninstall_no_host_mounts "$directory" && uninstall_no_other_container_mounts "$directory" '' || return 1
  instance_trusted_runtime_parent || return 1
  if [[ -e "$directory" ]]; then
    [[ -d "$directory" && ! -L "$directory" && "$(realpath -e -- "$directory")" == "$directory" &&
       ! -e "$directory/instance.conf" && ! -L "$directory/instance.conf" ]] || return 1
    # Keep residual data as-is; do not recursively chmod/chown/delete it.
    if [[ "$directory" == "/opt/fluidweb/$name" ]]; then
      quarantine="$(host_dependencies_root mktemp -d "/opt/fluidweb/.fluidweb-dev-recovery.XXXXXXXX")" || return 1
      host_dependencies_root mv -T -- "$directory" "$quarantine/runtime" || return 1
    else
      [[ -O "$directory" && -w "${directory%/*}" ]] || return 1
      quarantine="$(mktemp -d "${directory%/*}/.fluidweb-dev-recovery.XXXXXXXX")" || return 1
      mv -T -- "$directory" "$quarantine/runtime" || return 1
    fi
    printf 'Residual runtime preserved: %s/runtime\n' "$quarantine"
  fi
  [[ ! -e "$directory" && ! -L "$directory" ]] || return 1
  instance_slot_unregister Development "$name" "$directory" || return 1
  echo 'Orphan Development slot released. Database archive retained.'
)

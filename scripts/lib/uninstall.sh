#!/usr/bin/env bash
# Permanent removal of one verified installation. Never prune shared resources.

# Refuse mounted directories (including nested bind mounts) and other container users.
uninstall_no_host_mounts() {
  local target="$1" mounts path
  [[ "$target" =~ ^/[a-zA-Z0-9._/-]+$ ]] || return 1
  mounts="$(findmnt -rn -o TARGET)" || return 1
  while IFS= read -r path; do
    [[ "$path" != "$target" && "$path" != "$target/"* ]] || return 1
  done <<< "$mounts"
}

uninstall_no_other_container_mounts() {
  local target="$1" allowed="$2" ids id mounts path canonical
  ids="$(docker_install_command "$DOCKER_ACCESS" ps -a --no-trunc --format '{{.ID}}')" || return 1
  while IFS= read -r id; do
    [[ -n "$id" ]] || continue
    [[ "$id" =~ ^[0-9a-f]{64}$ ]] || return 1
    [[ "|$allowed|" != *"|$id|"* ]] || continue
    mounts="$(docker_install_command "$DOCKER_ACCESS" container inspect --format '{{range .Mounts}}{{if eq .Type "bind"}}{{println .Source}}{{end}}{{end}}' "$id")" || return 1
    while IFS= read -r path; do
      [[ -n "$path" ]] || continue
      canonical="$(realpath -m -- "$path")" || return 1
      if [[ "$canonical" == / || "$canonical" == "$target" || "$canonical" == "$target/"* || "$target" == "$canonical/"* ]]; then
        printf 'Another container uses the directory: %s\n' "$id" >&2
        return 1
      fi
    done <<< "$mounts"
  done <<< "$ids"
}

uninstall_check_nginx() {
  local name="$1" directory="$2" file="/etc/nginx/conf.d/fluidweb-$1.conf" binary environment
  [[ -e "$file" || -L "$file" ]] || return 0
  [[ -d /etc/nginx/conf.d && ! -L /etc/nginx/conf.d && -f "$file" && ! -L "$file" &&
     "$(stat -c %u -- "$file")" == 0 &&
     -f "$directory/nginx.conf" && ! -L "$directory/nginx.conf" && -O "$directory/nginx.conf" ]] || return 1
  environment="$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" || return 1
  [[ "$(head -n 1 -- "$file")" == "# Managed FluidWeb $environment instance: $name" ]] || return 1
  cmp -s -- "$file" "$directory/nginx.conf" || return 1
  binary="$(host_dependencies_nginx)" || return 1
  host_dependencies_root "$binary" -t >/dev/null 2>&1
}

uninstall_remove_nginx() {
  local name="$1" directory="$2" file="/etc/nginx/conf.d/fluidweb-$1.conf" backup binary active=0
  [[ -e "$file" || -L "$file" ]] || return 0
  uninstall_check_nginx "$name" "$directory" || return 1
  binary="$(host_dependencies_nginx)" || return 1
  if host_dependencies_root /usr/bin/systemctl is-active --quiet nginx; then active=1; fi
  backup="$(host_dependencies_root mktemp "/etc/nginx/conf.d/.fluidweb-$name-uninstall.XXXXXXXX")" || return 1
  if ! host_dependencies_root mv -T -- "$file" "$backup"; then
    host_dependencies_root rm -- "$backup" || :
    return 1
  fi
  if ! host_dependencies_root "$binary" -t || { (( active )) && ! host_dependencies_root /usr/bin/systemctl reload nginx; }; then
    host_dependencies_root mv -T -- "$backup" "$file" || { echo "Nginx recovery file: $backup" >&2; return 1; }
    if (( active )); then host_dependencies_root /usr/bin/systemctl reload nginx || :; fi
    return 1
  fi
  host_dependencies_root rm -- "$backup"
}

uninstall_check_instance() {
  local name="$1" directory="$2" root="$3" environment="$4" ids
  instance_slot_validate "$environment" "$name" "$directory" || return 1
  instance_trusted_runtime_parent || return 1
  if [[ "$directory" != "/opt/fluidweb/$name" ]]; then
    [[ -w "${directory%/*}" && -x "${directory%/*}" ]] || { echo 'Custom runtime parent must be writable by the operator.' >&2; return 1; }
  fi
  # The runtime must not contain the source checkout or be inside it.
  [[ "$directory" != "$root" && "$directory" != "$root/"* && "$root" != "$directory/"* ]] || return 1
  [[ "$(stat -c %a -- "$directory")" == 700 ]] || return 1
  reinstall_check_runtime "$name" "$directory" "$root" "$environment" || {
    echo 'Runtime identity or configuration could not be verified.' >&2; return 1;
  }
  ids="$(reinstall_check_resources "$name" "$directory" ids)" || {
    echo 'Docker resource ownership could not be verified.' >&2; return 1;
  }
  uninstall_no_host_mounts "$directory" || { echo 'Runtime contains a host mount or mount inspection failed.' >&2; return 1; }
  uninstall_no_other_container_mounts "$directory" "$ids" || return 1
  uninstall_check_nginx "$name" "$directory" || { echo 'Nginx vhost ownership or configuration could not be verified.' >&2; return 1; }
  printf '%s\n' "$ids"
}

uninstall_instance() (
  set +x
  local name="$1" directory="$2" root="$3" environment="$4" confirmation="$5" callback="${6:-}"
  local ids db backend frontend id
  [[ "$confirmation" == "$name" ]] || return 1
  ids="$(uninstall_check_instance "$name" "$directory" "$root" "$environment")" || return 1
  operation_progress "$callback" 1 4
  uninstall_remove_nginx "$name" "$directory" || { echo 'Nginx vhost removal failed.' >&2; return 1; }
  operation_progress "$callback" 2 4
  if [[ "$ids" != absent ]]; then
    IFS='|' read -r db backend frontend <<< "$ids"
    for id in "$frontend" "$backend" "$db"; do
      [[ -n "$id" ]] || continue
      docker_install_command "$DOCKER_ACCESS" container rm -f "$id" || return 1
    done
    # The exact volume/network were verified above; do not force removal.
    docker_install_command "$DOCKER_ACCESS" volume rm "${name}_db-data" || return 1
    docker_install_command "$DOCKER_ACCESS" network rm "${name}_default" || return 1
  fi
  database_check_project "$name" || return 1
  operation_progress "$callback" 3 4
  uninstall_no_host_mounts "$directory" || return 1
  uninstall_no_other_container_mounts "$directory" '' || return 1
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" &&
     "$(realpath -e -- "$directory")" == "$directory" &&
     "$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME)" == "$name" ]] || return 1
  # The fixed runtime parent is root-owned; an unprivileged rm could empty
  # the slot but fail to remove its directory. Use explicitly approved sudo
  # only for this verified fixed slot, never for a caller-supplied custom path.
  instance_slot_validate "$environment" "$name" "$directory" || return 1
  instance_trusted_runtime_parent || return 1
  if [[ "$directory" == "/opt/fluidweb/$name" ]]; then
    host_dependencies_root rm -rf --one-file-system -- "$directory" || return 1
  else
    rm -rf --one-file-system -- "$directory" || return 1
  fi
  [[ ! -e "$directory" && ! -L "$directory" ]] || return 1
  instance_slot_unregister "$environment" "$name" "$directory" || return 1
  operation_progress "$callback" 4 4
)

uninstall_check_checkout() (
  local root="$1" directory="$2" allowed="$3" top worktrees other
  [[ "$root" =~ ^/[a-zA-Z0-9._/-]+$ && "$root" == /*/* && "$root" != / && "$root" != "${HOME:-}" &&
     "$root" != /opt/fluidweb && "$root" != /usr/local && "$root" != /var/lib &&
     -d "$root" && ! -L "$root" && -O "$root" && "$(realpath -e -- "$root")" == "$root" &&
     -d "$root/.git" && ! -L "$root/.git" ]] || return 1
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE
  top="$(git -C "$root" rev-parse --show-toplevel)" || return 1
  [[ "$top" == "$root" ]] || return 1
  git -C "$root" ls-files --error-unmatch install.sh scripts/admin_menu.sh >/dev/null || return 1
  worktrees="$(git -C "$root" worktree list --porcelain)" || return 1
  [[ "$(grep -c '^worktree ' <<< "$worktrees")" == 1 ]] || return 1
  uninstall_no_host_mounts "$root" || return 1
  uninstall_no_other_container_mounts "$root" "$allowed" || return 1
  # Be conservative about other standard-location installations, even when stopped.
  shopt -s nullglob
  for other in /opt/fluidweb/*; do
    [[ "$other" == "$directory" ]] && continue
    if [[ -d "$other" && ( -e "$other/instance.conf" || ! -r "$other" || ! -x "$other" ) ]]; then
      printf 'Another installation exists: %s\n' "$other" >&2
      return 1
    fi
  done
  return 0
)

uninstall_checkout() (
  local root="$1" directory="$2" confirmation="$3" callback="${4:-}"
  [[ "$confirmation" == "$root" && ! -e "$directory" && ! -L "$directory" ]] || return 1
  uninstall_check_checkout "$root" "$directory" '' || return 1
  operation_progress "$callback" 1 2
  cd / || return 1
  rm -rf --one-file-system -- "$root" || return 1
  [[ ! -e "$root" && ! -L "$root" ]] || return 1
  operation_progress "$callback" 2 2
)

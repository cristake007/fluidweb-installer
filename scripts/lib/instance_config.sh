#!/usr/bin/env bash
# Configuration preparation only: no services, vhosts or application bootstrap.

# Exactly two permanent, host-local installation slots.
instance_slot_name() {
  case "$1" in
    Development) printf '%s\n' fluidweb-dev ;;
    Production) printf '%s\n' fluidweb-prod ;;
    *) return 1 ;;
  esac
}

instance_slot_file() {
  local key
  key="$(instance_slot_name "$1")" || return 1
  printf '/opt/fluidweb/.%s.path\n' "$key"
}

instance_name_valid() {
  local mode="$1" name="$2" default
  default="$(instance_slot_name "$mode")" || return 1
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ && "$name" != backups &&
     ( "$name" == "$default" || ( "$name" != fluidweb-dev && "$name" != fluidweb-prod ) ) ]]
}

# One slot per environment; path is persisted independently of runtime files.
instance_slot_candidate() {
  local mode="$1" name="$2" directory="$3"
  instance_name_valid "$mode" "$name" || { echo 'Invalid instance name.' >&2; return 1; }
  [[ "${directory##*/}" == "$name" &&
     "$directory" =~ ^/[a-zA-Z0-9._/-]+$ && "$directory" != *//* &&
     "$directory" != */./* && "$directory" != */../* &&
     "$directory" != "/opt/fluidweb/backups/"* ]] || {
    printf 'Choose an absolute runtime path ending in %s.\n' "$name" >&2; return 1;
  }
}

instance_slot_path() {
  local name file directory
  name="$(instance_slot_name "$1")" || return 1
  file="$(instance_slot_file "$1")" || return 1
  instance_trusted_runtime_parent || return 1
  if [[ -e "$file" || -L "$file" ]]; then
    [[ -f "$file" && ! -L "$file" && "$(stat -c '%u:%a:%h' "$file")" == 0:644:1 ]] || return 1
    directory="$(cat -- "$file")" || return 1
    instance_slot_candidate "$1" "${directory##*/}" "$directory" || return 1
    printf '%s\n' "$directory"
  else
    printf '%s/%s\n' "${file%/*}" "$name"
  fi
}

instance_slot_validate() {
  local mode="$1" name="$2" directory="$3" expected
  instance_slot_candidate "$mode" "$name" "$directory" || return 1
  expected="$(instance_slot_path "$mode")" || return 1
  [[ "$directory" == "$expected" ]] || return 1
}

# The two slots share Docker and backup namespaces. Serialize reservations
# on the trusted registry directory so two installers cannot claim one name.
instance_slot_register() (
  local mode="$1" name="$2" directory="$3" current file base other_mode other lock_fd
  instance_slot_candidate "$mode" "$name" "$directory" || return 1
  file="$(instance_slot_file "$mode")" || return 1
  base="${file%/*}"
  instance_trusted_runtime_parent || return 1
  if [[ ! -d "$base" ]]; then
    host_dependencies_root mkdir -m 755 -- "$base" || [[ -d "$base" ]] || return 1
  fi
  instance_trusted_runtime_parent || return 1
  exec {lock_fd}<"$base" || return 1
  flock -x "$lock_fd" || return 1
  current="$(instance_slot_path "$mode")" || return 1
  if [[ -e "$file" || -L "$file" ]]; then
    [[ "$directory" == "$current" ]]
    return
  fi
  [[ "$directory" == "$current" || ( ! -e "$current" && ! -L "$current" ) ]] || return 1
  other_mode=Development
  [[ "$mode" != Development ]] || other_mode=Production
  other="$(instance_slot_path "$other_mode")" || return 1
  [[ "${other##*/}" != "$name" && "$directory" != "$other/"* && "$other" != "$directory/"* ]] || {
    echo 'Runtime name or directory overlaps the other environment.' >&2; return 1;
  }
  printf '%s\n' "$directory" | host_dependencies_root bash -c 'umask 022; set -C; cat > "$1"' bash "$file" || return 1
  instance_slot_validate "$mode" "$name" "$directory"
)

instance_slot_unregister() {
  local mode="$1" name="$2" directory="$3" file
  instance_slot_validate "$mode" "$name" "$directory" || return 1
  [[ ! -e "$directory" && ! -L "$directory" ]] || return 1
  file="$(instance_slot_file "$1")" || return 1
  if [[ -e "$file" || -L "$file" ]]; then
    host_dependencies_root rm -- "$file" || return 1
  fi
}

valid_domain() {
  local domain="$1" label
  local -a labels
  [[ "$domain" =~ ^[a-zA-Z0-9.-]+$ ]] || return 1
  [[ "${#domain}" -le 253 && "$domain" == *.* && "$domain" != .* && "$domain" != *. && "$domain" != *..* ]] || return 1
  IFS=. read -r -a labels <<< "$domain"
  for label in "${labels[@]}"; do
    [[ "$label" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]] || return 1
  done
  [[ ! "${labels[-1]}" =~ ^[0-9]+$ ]]
}

# Development also accepts a literal IPv4 address as the Nginx server name.
valid_instance_host() {
  local mode="$1" host="$2" octet
  local -a octets
  if valid_domain "$host"; then return 0; fi
  [[ "$mode" == Development && "$host" =~ ^(0|[1-9][0-9]{0,2})(\.(0|[1-9][0-9]{0,2})){3}$ ]] || return 1
  IFS=. read -r -a octets <<< "$host"
  for octet in "${octets[@]}"; do
    (( 10#$octet <= 255 )) || return 1
  done
}

# Public-IP lookup is opt-in (Public IP mode), over HTTPS. Never infer the
# public address from Docker interfaces or private addresses on a NAT host.
valid_public_ipv4() {
  local address="$1" a b c d
  [[ "$address" =~ ^(0|[1-9][0-9]{0,2})(\.(0|[1-9][0-9]{0,2})){3}$ ]] || return 1
  valid_instance_host Development "$address" || return 1
  IFS=. read -r a b c d <<< "$address"
  # Reject private, loopback, link-local, carrier NAT, documentation,
  # benchmark, multicast and reserved ranges.
  (( a > 0 && a < 224 && a != 10 && a != 127 )) || return 1
  (( !(a == 100 && b >= 64 && b <= 127) &&
     !(a == 169 && b == 254) &&
     !(a == 172 && b >= 16 && b <= 31) &&
     !(a == 192 && b == 168) &&
     !(a == 192 && b == 0 && (c == 0 || c == 2)) &&
     !(a == 198 && (b == 18 || b == 19)) &&
     !(a == 198 && b == 51 && c == 100) &&
     !(a == 203 && b == 0 && c == 113) ))
}

instance_public_ipv4() {
  local address=''
  if type -P curl >/dev/null 2>&1; then
    address="$(curl --ipv4 --fail --silent --show-error --connect-timeout 5 --max-time 10 --noproxy '*' https://api.ipify.org)" || return 1
  elif type -P wget >/dev/null 2>&1; then
    address="$(wget -4 -q -O - --no-proxy --timeout=10 --tries=1 https://api.ipify.org)" || return 1
  else
    printf '%s\n' 'Public IP detection requires curl or wget on the host.' >&2
    return 1
  fi
  valid_public_ipv4 "$address" || return 1
  printf '%s\n' "$address"
}

instance_is_local_host() {
  case "$1" in
    localhost|127.0.0.1|*.localhost) return 0 ;;
    *) return 1 ;;
  esac
}

# Inspect only the selected instance directory, including hidden files.
instance_check_runtime_target() (
  local directory="$1"
  if [[ -L "$directory" ]]; then
    printf '%s\n' 'Runtime directory must not be a symbolic link.' >&2; return 1
  fi
  [[ -e "$directory" ]] || return 0
  if [[ ! -d "$directory" || ! -O "$directory" || ! -r "$directory" || ! -w "$directory" || ! -x "$directory" ]]; then
    printf '%s\n' 'Existing runtime path must be a readable, writable directory owned by the current user.' >&2; return 1
  fi
  unset GLOBIGNORE
  shopt -u failglob
  shopt -s dotglob nullglob
  local -a entries=("$directory"/*)
  if (( ${#entries[@]} != 0 )); then
    printf 'Runtime directory is not empty: %s. Choose an empty or new directory. No files will be overwritten.\n' "$directory" >&2
    return 1
  fi
)

# Privileged creation is limited to the standard runtime location under a
# root-controlled path. Never delegate arbitrary custom paths to sudo.
instance_trusted_runtime_parent() {
  local path metadata owner mode canonical
  for path in / /opt /opt/fluidweb; do
    if [[ "$path" == /opt/fluidweb && ! -e "$path" && ! -L "$path" ]]; then continue; fi
    canonical="$(realpath -e -- "$path" 2>/dev/null)" || return 1
    [[ "$canonical" == "$path" && -d "$path" ]] || return 1
    metadata="$(stat -c '%u %a' -- "$path" 2>/dev/null)" || return 1
    read -r owner mode <<< "$metadata"
    [[ "$owner" == 0 && "$mode" =~ ^[0-7]{3,4}$ ]] || return 1
    (( (8#$mode & 8#22) == 0 )) || return 1
  done
}

# Read-only classification. A pre-existing user-owned empty target needs no
# write permission on its parent. The caller validates the target and Git paths.
instance_runtime_plan() {
  local directory="$1" name="$2" parent canonical
  parent="${directory%/*}"
  parent="${parent:-/}"
  if [[ -e "$parent" || -L "$parent" ]]; then
    if ! canonical="$(realpath -e -- "$parent" 2>/dev/null)" ||
       [[ "$canonical" != "$parent" || ! -d "$parent" || ! -r "$parent" || ! -x "$parent" ]]; then
      printf '%s\n' 'Runtime parent must be an accessible directory without symlink traversal.' >&2
      return 1
    fi
    if [[ "$directory" != "/opt/fluidweb/$name" && ! -w "$parent" ]]; then
      printf '%s\n' 'Custom runtime parent must be writable by the current operator.' >&2; return 1
    fi
    if [[ -d "$directory" || -w "$parent" ]]; then
      printf '%s\n' direct
      return 0
    fi
  fi
  if [[ "$directory" != "/opt/fluidweb/$name" ]] || ! instance_trusted_runtime_parent; then
    printf '%s\n' 'Choose a writable runtime parent. Automatic privileged creation is limited to /opt/fluidweb/<instance-name> under a root-controlled path.' >&2
    return 1
  fi
  if [[ -e "$directory" || -L "$directory" ]]; then
    printf '%s\n' 'Existing runtime paths will not be taken over through sudo.' >&2
    return 1
  fi
  if (( EUID == 0 )); then
    printf '%s\n' create-base
  else
    printf '%s\n' sudo
  fi
}

instance_validate() {
  local mode="$1" name="$2" directory="$3" domain="$4" port="$5" repo="$6"
  local parent root ancestor plan rc=0 validation="${7:-strict}"
  case "$mode" in Development|Production) ;; *) printf '%s\n' 'Invalid environment.' >&2; return 1 ;; esac
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ ]] || { printf '%s\n' 'Invalid instance name.' >&2; return 1; }
  domain="${domain,,}"
  valid_instance_host "$mode" "$domain" || { printf '%s\n' 'Invalid domain.' >&2; return 1; }
  if [[ ! "$port" =~ ^[1-9][0-9]{0,4}$ ]] || (( 10#$port < 1024 || 10#$port > 65535 )); then
    printf '%s\n' 'Choose an upstream port from 1024 to 65535.' >&2; return 1
  fi
  if [[ ! "$directory" =~ ^/[a-zA-Z0-9._/-]+$ || "$directory" == */ || "$directory" == *//* || "$directory" == */./* || "$directory" == */../* || "$directory" == */. || "$directory" == */.. ]]; then
    printf '%s\n' 'Choose an absolute, normalized runtime path (letters, digits, dot, underscore, hyphen, slash).' >&2; return 1
  fi
  instance_check_runtime_target "$directory" || return 1
  parent="${directory%/*}"
  parent="${parent:-/}"
  plan="$(instance_runtime_plan "$directory" "$name")" || return 1
  if [[ "$validation" != plan && "$plan" != direct ]]; then
    printf '%s\n' 'Runtime directory must be prepared before configuration is written.' >&2; return 1
  fi
  if ! root="$(realpath -e -- "$repo" 2>/dev/null)"; then
    printf '%s\n' 'Cannot identify the source repository.' >&2; return 1
  fi
  if [[ "$directory" == "$root" || "$directory" == "$root/"* ]]; then
    printf '%s\n' 'Runtime configuration and secrets must be outside the source repository.' >&2; return 1
  fi
  ancestor="$parent"
  while true; do
    if [[ -e "$ancestor/.git" || -L "$ancestor/.git" ]]; then
      printf 'Runtime directory is inside a Git worktree: %s. Choose a directory outside that repository.\n' "$ancestor" >&2; return 1
    fi
    [[ "$ancestor" != / ]] || break
    ancestor="${ancestor%/*}"
    ancestor="${ancestor:-/}"
  done
  requirements_port "$port" || rc=$?
  case "$rc" in
    0) ;;
    1) printf 'Upstream port %s already has a TCP listener.\n' "$port" >&2; return 1 ;;
    *) printf 'Cannot verify availability of upstream port %s.\n' "$port" >&2; return 1 ;;
  esac
}

# Called only after Install and explicit consent when sudo is required.
# mkdir never adopts an existing target; chown is limited to the newly created
# child under the verified root-controlled runtime base.
instance_prepare_runtime_path() {
  local mode="$1" name="$2" directory="$3" domain="$4" port="$5" repo="$6"
  local approval="${7:-none}" plan group
  instance_validate "$mode" "$name" "$directory" "$domain" "$port" "$repo" plan || return 1
  plan="$(instance_runtime_plan "$directory" "$name")" || return 1
  case "$plan" in
    direct) return 0 ;;
    create-base)
      mkdir -m 755 -- /opt/fluidweb || return 1 ;;
    sudo)
      if [[ "$approval" != sudo ]]; then
        printf '%s\n' 'Runtime preparation requires explicit sudo approval.' >&2; return 1
      fi
      group="$(id -g)" || return 1
      if [[ ! -e /opt/fluidweb && ! -L /opt/fluidweb ]]; then
        sudo -- mkdir -m 755 -- /opt/fluidweb || return 1
      fi
      instance_trusted_runtime_parent || return 1
      # Do not chown an existing directory, even if it is empty.
      sudo -- mkdir -m 700 -- "$directory" || return 1
      if ! sudo -- chown --no-dereference -- "$EUID:$group" "$directory"; then
        printf 'Could not assign ownership of the newly created directory: %s. Existing files were not removed.\n' "$directory" >&2
        return 1
      fi ;;
    *) return 1 ;;
  esac
  instance_validate "$mode" "$name" "$directory" "$domain" "$port" "$repo"
}

instance_write_secret() {
  local file="$1" secret
  # Called only from instance_prepare, where tracing is disabled.
  secret="$(od -An -N32 -tx1 /dev/urandom | tr -d '[:space:]')" || return 1
  [[ "$secret" =~ ^[0-9a-f]{64}$ ]] || return 1
  printf '%s\n' "$secret" > "$file" && chmod 600 -- "$file"
}

instance_prepare() (
  set +x
  umask 077
  local mode="$1" name="$2" directory="$3" domain="$4" port="$5" repo="$6"
  domain="${domain,,}"
  instance_validate "$mode" "$name" "$directory" "$domain" "$port" "$repo" || return 1
  # A new directory or a user-owned empty directory is accepted. Recheck
  # before writing; exclusive creation of secrets also guards concurrent runs.
  if [[ -e "$directory" || -L "$directory" ]]; then
    instance_check_runtime_target "$directory" || return 1
    if ! chmod 700 -- "$directory"; then
      printf '%s\n' 'Could not secure the empty runtime directory.' >&2; return 1
    fi
  elif ! mkdir -m 700 -- "$directory"; then
    printf '%s\n' 'Could not reserve runtime directory.' >&2; return 1
  fi
  set -C
  if ! mkdir -m 700 -- "$directory/custom" "$directory/secrets" ||
     ! instance_write_secret "$directory/secrets/database-password" ||
     ! instance_write_secret "$directory/secrets/postgres-admin-password" ||
     ! instance_write_secret "$directory/secrets/app-secret"; then
    printf 'Configuration incomplete at %s; existing files were preserved.\n' "$directory" >&2
    return 1
  fi
  # Data only; future readers must parse these fields, never source this file.
  # Write metadata last so a partial directory cannot report PREPARED.
  if ! printf '%s\n' 'FORMAT_VERSION=1' 'STATE=prepared' \
      "ENVIRONMENT=$mode" "INSTANCE_NAME=$name" "DOMAIN=$domain" \
      "FRONTEND_HOST=127.0.0.1" "FRONTEND_PORT=$port" \
      "COMPOSE_PROJECT_NAME=$name" 'COMPOSE_FILE=compose.yaml' \
      'DATABASE_HOST=db' 'DATABASE_PORT=5432' 'DATABASE_NAME=fluidweb' 'DATABASE_USER=fluidweb' \
      'DATABASE_PASSWORD_FILE=secrets/database-password' \
      'DATABASE_ADMIN_PASSWORD_FILE=secrets/postgres-admin-password' \
      'APP_SECRET_FILE=secrets/app-secret' > "$directory/instance.conf.tmp" ||
     ! chmod 600 -- "$directory/instance.conf.tmp" ||
     ! ln -T -- "$directory/instance.conf.tmp" "$directory/instance.conf" ||
     ! rm -- "$directory/instance.conf.tmp"; then
    printf 'Configuration incomplete at %s; existing files were preserved.\n' "$directory" >&2
    return 1
  fi
)

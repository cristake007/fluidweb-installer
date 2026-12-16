#!/usr/bin/env bash
# Configuration preparation only: no services, vhosts or application bootstrap.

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

instance_validate() {
  local mode="$1" name="$2" directory="$3" domain="$4" port="$5" repo="$6"
  local parent canonical root ancestor rc=0
  case "$mode" in Development|Production) ;; *) printf '%s\n' 'Invalid environment.' >&2; return 1 ;; esac
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ ]] || { printf '%s\n' 'Invalid instance name.' >&2; return 1; }
  domain="${domain,,}"
  valid_domain "$domain" || { printf '%s\n' 'Invalid domain.' >&2; return 1; }
  if [[ ! "$port" =~ ^[1-9][0-9]{0,4}$ ]] || (( 10#$port < 1024 || 10#$port > 65535 )); then
    printf '%s\n' 'Choose an upstream port from 1024 to 65535.' >&2; return 1
  fi
  if [[ ! "$directory" =~ ^/[a-zA-Z0-9._/-]+$ || "$directory" == */ || "$directory" == *//* || "$directory" == */./* || "$directory" == */../* || "$directory" == */. || "$directory" == */.. ]]; then
    printf '%s\n' 'Choose an absolute, normalized runtime path (letters, digits, dot, underscore, hyphen, slash).' >&2; return 1
  fi
  instance_check_runtime_target "$directory" || return 1
  parent="${directory%/*}"
  parent="${parent:-/}"
  if ! canonical="$(realpath -e -- "$parent" 2>/dev/null)" || [[ "$canonical" != "$parent" || ! -d "$parent" || ! -w "$parent" || ! -x "$parent" ]]; then
    printf '%s\n' 'Runtime parent must already exist, be writable and not traverse symlinks. Choose another directory.' >&2; return 1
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
  if ! mkdir -m 700 -- "$directory/secrets" ||
     ! instance_write_secret "$directory/secrets/database-password" ||
     ! instance_write_secret "$directory/secrets/app-secret"; then
    printf 'Configuration incomplete at %s; existing files were preserved.\n' "$directory" >&2
    return 1
  fi
  # Data only; future readers must parse these fields, never source this file.
  # Write metadata last so a partial directory cannot report PREPARED.
  if ! printf '%s\n' 'FORMAT_VERSION=1' 'STATE=prepared' \
      "ENVIRONMENT=$mode" "INSTANCE_NAME=$name" "DOMAIN=$domain" \
      "FRONTEND_HOST=127.0.0.1" "FRONTEND_PORT=$port" \
      'DATABASE_PASSWORD_FILE=secrets/database-password' \
      'APP_SECRET_FILE=secrets/app-secret' > "$directory/instance.conf.tmp" ||
     ! chmod 600 -- "$directory/instance.conf.tmp" ||
     ! ln -T -- "$directory/instance.conf.tmp" "$directory/instance.conf" ||
     ! rm -- "$directory/instance.conf.tmp"; then
    printf 'Configuration incomplete at %s; existing files were preserved.\n' "$directory" >&2
    return 1
  fi
)

#!/usr/bin/env bash

[[ -n "${__LIB_ENV_SH:-}" ]] && return 0
__LIB_ENV_SH=1

: "${ENV_VARS_FILE:=${PROJECT_ROOT:-$(pwd)}/.env}"

validate_env_key() {
  [[ "${1:-}" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]]
}

env_encode_value() {
  local value="$1"
  local encoded="'" char
  local index

  if [[ "$value" == *$'\n'* || "$value" == *$'\r'* ]]; then
    echo_error "Environment values cannot contain newlines."
    return 1
  fi

  for ((index = 0; index < ${#value}; index++)); do
    char="${value:index:1}"
    if [[ "$char" == "'" ]]; then
      encoded+="'\\''"
    else
      encoded+="$char"
    fi
  done
  encoded+="'"
  printf '%s' "$encoded"
}

env_decode_value() {
  local encoded="$1"
  local decoded="" char
  local length=${#encoded} index=1

  (( length >= 2 )) || return 1

  # Read legacy values written by older admin-kit versions without evaluating
  # their contents. Saving the value again migrates it to the safe format.
  if [[ "${encoded:0:1}" == '"' && "${encoded:length-1:1}" == '"' ]]; then
    decoded="${encoded:1:length-2}"
    [[ "$decoded" != *'"'* ]] || return 1
    printf '%s' "$decoded"
    return 0
  fi

  if [[ "${encoded:0:1}" != "'" ]] \
    || [[ "${encoded:length-1:1}" != "'" ]]; then
    return 1
  fi

  while (( index < length - 1 )); do
    if [[ "${encoded:index:4}" == "'\\''" ]]; then
      decoded+="'"
      ((index += 4))
      continue
    fi

    char="${encoded:index:1}"
    [[ "$char" != "'" ]] || return 1
    decoded+="$char"
    ((index += 1))
  done

  printf '%s' "$decoded"
}

ensure_env_path() {
  case "$ENV_VARS_FILE" in
    /*) : ;;
    *) ENV_VARS_FILE="${PROJECT_ROOT:-$(pwd)}/$ENV_VARS_FILE" ;;
  esac
}

initialize_env_file() {
  ensure_env_path
  local env_dir
  env_dir=$(dirname "$ENV_VARS_FILE")

  mkdir -p "$env_dir" || {
    echo_error "Cannot create directory: $env_dir"
    return 1
  }

  if [[ ! -f "$ENV_VARS_FILE" ]]; then
    touch "$ENV_VARS_FILE" || {
      echo_error "Cannot create $ENV_VARS_FILE"
      return 1
    }
    chmod 600 "$ENV_VARS_FILE"
    echo_success "Created environment file: $ENV_VARS_FILE"
  else
    chmod 600 "$ENV_VARS_FILE" || {
      echo_error "Cannot protect $ENV_VARS_FILE"
      return 1
    }
    echo_info "Environment file already exists: $ENV_VARS_FILE"
  fi
}

save_env_var() {
  ensure_env_path
  if [[ ! -f "$ENV_VARS_FILE" ]]; then
    echo_error "Environment file does not exist. Run initialization first."
    return 1
  fi

  if [[ $# -eq 0 ]]; then
    echo_error "No variables provided"
    echo_info "Usage: save_env_var VAR1 VAR2 ..."
    return 1
  fi

  local updates=() tmp
  tmp="$(mktemp "${ENV_VARS_FILE}.tmp.XXXXXX")" || return 1
  chmod 600 "$tmp"

  while [[ $# -gt 0 ]]; do
    local var_name="$1"
    shift
    if ! validate_env_key "$var_name"; then
      echo_error "Invalid variable name: '$var_name'"
      rm -f "$tmp"
      return 1
    fi
    if [[ ! -v "$var_name" ]]; then
      echo_error "Variable '$var_name' is not set"
      rm -f "$tmp"
      return 1
    fi
    updates+=("$var_name")
  done

  while IFS= read -r line || [[ -n "$line" ]]; do
    local skip=false
    for v in "${updates[@]}"; do
      if [[ "$line" == "export $v="* ]]; then
        skip=true
        break
      fi
    done
    [[ "$skip" == true ]] || printf '%s\n' "$line" >> "$tmp"
  done < "$ENV_VARS_FILE"

  for v in "${updates[@]}"; do
    local encoded
    encoded="$(env_encode_value "${!v}")" || {
      rm -f "$tmp"
      return 1
    }
    printf 'export %s=%s\n' "$v" "$encoded" >> "$tmp"
  done

  mv "$tmp" "$ENV_VARS_FILE" || {
    rm -f "$tmp"
    return 1
  }
  chmod 600 "$ENV_VARS_FILE" || return 1
  echo_success "Updated environment variables: ${updates[*]}"
}

list_env_vars() {
  ensure_env_path
  [[ -f "$ENV_VARS_FILE" ]] || { echo_info "No env file: $ENV_VARS_FILE"; return 0; }
  grep -E '^export [A-Za-z_][A-Za-z0-9_]*=' "$ENV_VARS_FILE" || true
}

get_env_var() {
  ensure_env_path
  local key="$1"
  validate_env_key "$key" || {
    echo_error "Invalid variable name: '$key'"
    return 1
  }
  [[ -f "$ENV_VARS_FILE" ]] || return 1

  local line encoded value="" found=0
  while IFS= read -r line || [[ -n "$line" ]]; do
    if [[ "$line" == "export $key="* ]]; then
      encoded="${line#*=}"
      value="$(env_decode_value "$encoded")" || {
        echo_error "Invalid encoded value for: $key"
        return 1
      }
      found=1
    fi
  done < "$ENV_VARS_FILE"

  [[ "$found" -eq 1 ]] || return 1
  printf '%s\n' "$value"
}

unset_env_var() {
  ensure_env_path
  local key="$1"
  validate_env_key "$key" || {
    echo_error "Invalid variable name: '$key'"
    return 1
  }
  [[ -f "$ENV_VARS_FILE" ]] || { echo_error "No env file: $ENV_VARS_FILE"; return 1; }
  local tmp line
  tmp="$(mktemp "${ENV_VARS_FILE}.tmp.XXXXXX")" || return 1
  chmod 600 "$tmp"
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ "$line" == "export $key="* ]] || printf '%s\n' "$line" >> "$tmp"
  done < "$ENV_VARS_FILE"
  mv "$tmp" "$ENV_VARS_FILE" || {
    rm -f "$tmp"
    return 1
  }
  chmod 600 "$ENV_VARS_FILE" || return 1
  echo_success "Removed variable: $key"
}

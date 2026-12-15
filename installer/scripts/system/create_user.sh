#!/usr/bin/env bash
set -Eeuo pipefail
# NON-INSTALLER: utility/orchestration script; not part of installer workflow contract.

THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"
require "lib/ui.sh"
require "lib/core.sh"
require "lib/validate.sh"
trap err_trap ERR

need_sudo || exit 1

prompt_new_password() {
  local username="$1"
  local password confirm_password

  if [[ ! -t 0 ]]; then
    echo_error "Interactive password entry requires a terminal."
    return 1
  fi

  while true; do
    printf "Enter password for '%s': " "$username" >&2
    read -r -s password
    printf "\n" >&2

    if [[ -z "$password" ]]; then
      echo_error "Password cannot be empty."
      continue
    fi

    printf "Confirm password for '%s': " "$username" >&2
    read -r -s confirm_password
    printf "\n" >&2

    if [[ "$password" != "$confirm_password" ]]; then
      echo_error "Passwords do not match. Try again."
      continue
    fi

    USER_PASSWORD="$password"
    return 0
  done
}

main() {
  local username
  echo_info "This script will create a new user with sudo privileges."
  echo_info "Allowed format: starts with a letter; then lowercase letters, digits, '_' or '-'; max 32 chars."
  echo

  menu_confirm "Do you want to continue?"

  while true; do
    read -r -p "Enter a username to create: " username
    if ! validate_username "$username"; then
      echo_error "Invalid username. Example: admin01"
      continue
    fi

    if user_exists "$username"; then
      echo_info "User '$username' already exists."
      confirm "Add '$username' to sudo group anyway?" && {
        run_as_root usermod -aG sudo "$username"
        echo_success "User '$username' added to sudo group."
      }
      break
    fi

    prompt_new_password "$username" || exit 1
    echo_note "Creating user '$username'..."
    run_as_root useradd -m -s /bin/bash "$username"
    run_as_root chpasswd <<< "${username}:${USER_PASSWORD}"
    echo_note "Adding '$username' to 'sudo' group..."
    run_as_root usermod -aG sudo "$username"
    echo_success "User '$username' created and added to sudo group."
    break
  done
}

main "$@"

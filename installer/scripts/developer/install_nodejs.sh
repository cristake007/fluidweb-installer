#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/workflow.sh"
trap err_trap ERR
need_sudo || exit 1

check_installed() {
  if [[ "${NODE_SETUP_TARGET}" == "current" ]]; then
    command_exists node
  else
    command_exists node && node -v | grep -q "^v${NODE_SETUP_TARGET}"
  fi
}

check_conflicts() {
  return 0
}

install_step() {
  apt_update || return 1
  apt_install ca-certificates curl gnupg || return 1
  curl -fsSL "https://deb.nodesource.com/setup_${NODE_SETUP_TARGET}.x" \
    | run_as_root env DEBIAN_FRONTEND=noninteractive bash - || return 1
  apt_install nodejs || return 1
  wf_mark_changed "Installed Node.js ${NODE_LABEL}"
}

verify_step() {
  check_installed
}

summary_step() {
  wf_default_summary "$1" "$2"
  node -v || true
  npm -v || true
}

main() {
  local choice

  echo_info "This installs Node.js from NodeSource."
  if ! menu_select choice "Enter your choice" "2" \
    "1|Node.js 18.x" \
    "2|Node.js 20.x" \
    "3|Node.js 22.x (LTS)" \
    "4|Node.js latest (current NodeSource release)" \
    "0|Back"; then
    exit 1
  fi

  case "$choice" in
    1)
      NODE_SETUP_TARGET="18"
      NODE_LABEL="18.x"
      ;;
    2)
      NODE_SETUP_TARGET="20"
      NODE_LABEL="20.x"
      ;;
    3)
      NODE_SETUP_TARGET="22"
      NODE_LABEL="22.x"
      ;;
    4)
      NODE_SETUP_TARGET="current"
      NODE_LABEL="latest"
      ;;
    0|q|Q)
      return_to_previous_menu
      ;;
    *)
      echo_error "Invalid choice: $choice"
      exit 1
      ;;
  esac

  menu_confirm "Continue with Node.js ${NODE_LABEL} installation?"
  run_install_workflow "nodejs" check_installed check_conflicts install_step summary_step verify_step
}

main "$@"

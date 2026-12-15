#!/usr/bin/env bash
set -Eeuo pipefail
# NON-INSTALLER: utility/orchestration script; not part of installer workflow contract.

THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"
require "lib/ui.sh"
require "lib/core.sh"
trap err_trap ERR

need_sudo || exit 1

run_script_step() {
  local rel_path="$1"
  run "$rel_path"
}

main() {
  echo_info "This installs ILIAS LMS with required dependencies."
  echo_info "Quick install only. Review official ILIAS docs for production hardening."
  echo

  menu_confirm "Do you want to continue?"

  run_step "Initialize env file" always_ok "run_script_step scripts/custom/env_file.sh" always_ok
  run_step "Update operating system" always_ok "run_script_step scripts/system/update_system.sh" always_ok
  run_step "Set timezone" always_ok "run_script_step scripts/system/set_timezone.sh" always_ok
  run_step "Set hostname" always_ok "run_script_step scripts/system/set_hostname.sh" always_ok
  run_step "Create sudo user" always_ok "run_script_step scripts/system/create_user.sh" always_ok

  confirm "Basic system setup complete. Continue with ILIAS requirements?" || { echo_info "Cancelled."; exit 0; }

  run "scripts/custom/create_directories.sh"
  run "scripts/system/common_packages.sh"
  run "scripts/webserver/apache2.sh"
  run "scripts/developer/install_php.sh"
  run "scripts/databases/install_mariadb.sh"
  run "scripts/custom/system_required_packages.sh"

  run_as_root apt-get clean
  run_as_root apt-get autoclean -y

  echo_success "ILIAS prerequisites installed."
}

main "$@"

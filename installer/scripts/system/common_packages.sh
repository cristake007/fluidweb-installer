#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/workflow.sh"
trap err_trap ERR
need_sudo || exit 1
PACKAGES=(curl wget git unzip zip ca-certificates gnupg lsb-release)
check_installed(){
  local package
  for package in "${PACKAGES[@]}"; do
    apt_package_installed "$package" || return 1
  done
}
check_conflicts(){ return 0; }
install_step(){
  local missing=() package
  for package in "${PACKAGES[@]}"; do
    apt_package_installed "$package" || missing+=("$package")
  done
  [[ ${#missing[@]} -eq 0 ]] && return 0
  apt_update || return 1
  apt_install "${missing[@]}" || return 1
  wf_mark_changed "Installed missing baseline packages: ${missing[*]}"
}
verify_step(){ check_installed; }
summary_step(){ wf_default_summary "$1" "$2"; }
main(){ echo_info "Install minimal baseline packages (shared by most scripts)."; menu_confirm "Do you want to continue?"; run_install_workflow "common_packages" check_installed check_conflicts install_step summary_step verify_step; }
main "$@"

#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/workflow.sh"
trap err_trap ERR
need_sudo || exit 1

check_installed(){ command_exists symfony; }
check_conflicts(){ return 0; }
install_step(){
  apt_update || return 1
  apt_install ca-certificates curl gnupg || return 1
  curl -1sLf 'https://dl.cloudsmith.io/public/symfony/stable/setup.deb.sh' \
    | run_as_root env DEBIAN_FRONTEND=noninteractive bash || return 1
  apt_update || return 1
  apt_install symfony-cli || return 1
  wf_mark_changed "Installed Symfony CLI"
}
verify_step(){ check_installed; }
summary_step(){ wf_default_summary "$1" "$2"; symfony -V | head -n1 || true; }

main(){ echo_info "This installs Symfony CLI."; menu_confirm "Do you want to continue?"; run_install_workflow "symfony" check_installed check_conflicts install_step summary_step verify_step; }
main "$@"

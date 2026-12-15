#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/workflow.sh"
trap err_trap ERR
need_sudo || exit 1

check_installed(){ command_exists python3 && command_exists pip3; }
check_conflicts(){ return 0; }
install_step(){
  apt_update || return 1
  apt_install python3 python3-pip python3-venv || return 1
  wf_mark_changed "Installed Python 3, pip, and venv"
}
verify_step(){ check_installed; }
summary_step(){ wf_default_summary "$1" "$2"; python3 --version || true; pip3 --version || true; }

main(){
  echo_info "This installs Python 3 with pip and venv support from your system repositories."
  menu_confirm "Continue with Python installation?"
  run_install_workflow "python" check_installed check_conflicts install_step summary_step verify_step
}
main "$@"

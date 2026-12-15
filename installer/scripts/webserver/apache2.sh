#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/service.sh"; require "lib/workflow.sh"
trap err_trap ERR
need_sudo || exit 1
check_installed(){ apt_package_installed apache2 && service_is_active apache2; }
check_conflicts(){ ! apt_package_installed nginx; }
install_step(){
  apt_update || return 1
  apt_install apache2 || return 1
  service_enable_now apache2 || return 1
  wf_mark_changed "Installed Apache2 and enabled service"
}
verify_step(){ check_installed; }
summary_step(){ wf_default_summary "$1" "$2"; service_status_line apache2; }
main(){ echo_info "This installs Apache2."; echo_info "Apache and Nginx conflict on ports 80/443."; menu_confirm "Do you want to continue?"; run_install_workflow "apache2" check_installed check_conflicts install_step summary_step verify_step; }
main "$@"

#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/service.sh"; require "lib/workflow.sh"
trap err_trap ERR
need_sudo || exit 1
check_installed(){
  (apt_package_installed mysql-server || apt_package_installed mysql-community-server) \
    && service_is_active mysql
}
check_conflicts(){
  if apt_package_installed mariadb-server; then
    echo_error "MariaDB is already installed. MySQL conflicts with MariaDB."
    return 1
  fi
  return 0
}
install_step(){
  apt_update || return 1
  if ! apt_install mysql-server; then
    add_mysql_repo || return 1
    apt_update || return 1
    apt_install mysql-server || return 1
  fi
  service_enable_now mysql || return 1
  wf_mark_changed "Installed MySQL and enabled service"
}
verify_step(){ check_installed && service_is_active mysql; }
summary_step(){ wf_default_summary "$1" "$2"; service_status_line mysql; }
main(){
  echo_info "This installs Oracle MySQL Server."
  echo_info "MySQL conflicts with MariaDB."
  menu_confirm "Do you want to continue?"
  if ! run_install_workflow "mysql" check_installed check_conflicts install_step summary_step verify_step; then
    exit 1
  fi
}
main "$@"

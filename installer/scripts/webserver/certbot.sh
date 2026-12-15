#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/service.sh"; require "lib/validate.sh"; require "lib/workflow.sh"
trap err_trap ERR

check_installed(){
  apt_package_installed certbot || return 1
  if [[ "$SERVER" == "apache" ]]; then
    apt_package_installed python3-certbot-apache
  else
    apt_package_installed python3-certbot-nginx
  fi
}
check_conflicts(){ detect_server; }
install_step(){
  apt_update || return 1
  apt_install certbot || return 1
  if [[ "$SERVER" == "apache" ]]; then
    apt_package_installed python3-certbot-apache || apt_install python3-certbot-apache || return 1
    service_enable_now apache2 || return 1
  else
    apt_package_installed python3-certbot-nginx || apt_install python3-certbot-nginx || return 1
    service_enable_now nginx || return 1
  fi
  wf_mark_changed "Installed Certbot for ${SERVER}"
}
verify_step(){
  apt_package_installed certbot || return 1
  if [[ "$SERVER" == "apache" ]]; then
    apt_package_installed python3-certbot-apache
  else
    apt_package_installed python3-certbot-nginx
  fi
}
summary_step(){ wf_default_summary "$1" "$2"; [[ "$SERVER" == "apache" ]] && service_status_line apache2 || service_status_line nginx; }
maybe_run_certbot_now(){ local flag; [[ "$SERVER" == "apache" ]] && flag="--apache" || flag="--nginx"; if confirm "Run Certbot now to obtain/renew certificates and auto-configure ${SERVER}?"; then run_as_root certbot "$flag"; run_as_root certbot renew --dry-run || echo_error "Renewal dry-run reported issues."; fi; }
warn_about_active_ufw(){
  local ufw_bin status
  ufw_bin="$(command -v ufw 2>/dev/null || true)"
  [[ -n "$ufw_bin" ]] || return 0
  status="$(run_as_root "$ufw_bin" status 2>/dev/null || true)"
  [[ "$status" == "Status: active"* ]] || return 0
  if ! grep -Eq '(^|[[:space:]])80(/tcp)?[[:space:]]+ALLOW' <<< "$status" \
    || ! grep -Eq '(^|[[:space:]])443(/tcp)?[[:space:]]+ALLOW' <<< "$status"; then
    echo_info "UFW is active. Ensure ports 80/tcp and 443/tcp are allowed before requesting a certificate."
  fi
}
main(){
  need_sudo || exit 1
  echo_info "This installs Certbot for Apache or Nginx."
  menu_confirm "Do you want to continue?"
  run_install_workflow "certbot" check_installed check_conflicts install_step summary_step verify_step
  warn_about_active_ufw
  maybe_run_certbot_now
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

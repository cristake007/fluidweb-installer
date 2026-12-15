#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/service.sh"; require "lib/workflow.sh"
trap err_trap ERR
need_sudo || exit 1

check_installed(){ item_is_installed docker && service_is_active docker; }
check_conflicts(){ return 0; }
install_step(){
  local codename arch pkg

  # Conflicting packages are optional, so absence/removal failure is non-fatal.
  for pkg in docker.io docker-doc docker-compose podman-docker containerd runc; do
    run_as_root apt-get remove -y "$pkg" >/dev/null 2>&1 || true
  done

  apt_update || return 1
  apt_install ca-certificates curl gnupg || return 1
  run_as_root install -m 0755 -d /etc/apt/keyrings || return 1
  curl -fsSL https://download.docker.com/linux/debian/gpg \
    | run_as_root gpg --dearmor -o /etc/apt/keyrings/docker.gpg || return 1
  run_as_root chmod a+r /etc/apt/keyrings/docker.gpg || return 1

  codename="$(. /etc/os-release && printf '%s' "$VERSION_CODENAME")" || return 1
  arch="$(dpkg --print-architecture)" || return 1
  [[ -n "$codename" && -n "$arch" ]] || return 1

  echo "deb [arch=${arch} signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian ${codename} stable" \
    | run_as_root tee /etc/apt/sources.list.d/docker.list >/dev/null || return 1
  apt_update || return 1
  apt_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin || return 1
  service_enable_now docker || return 1
  wf_mark_changed "Installed Docker CE and enabled service"
}
verify_step(){ item_is_installed docker && service_is_active docker; }
summary_step(){ wf_default_summary "$1" "$2"; docker -v || true; service_status_line docker; }

main(){
  local target_user
  echo_info "This installs Docker CE from Docker's APT repository."; menu_confirm "Do you want to continue?"
  run_install_workflow "docker" check_installed check_conflicts install_step summary_step verify_step
  target_user="${SUDO_USER:-$USER}"
  if id -nG "$target_user" | grep -qw docker; then
    echo_info "User '$target_user' is already in 'docker' group."
  elif confirm "Add '$target_user' to 'docker' group (use Docker without sudo)?"; then
    run_as_root usermod -aG docker "$target_user" || return 1
    echo_note "Log out and back in (or run 'newgrp docker') for group change to apply."
  fi
}
main "$@"

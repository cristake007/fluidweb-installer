#!/usr/bin/env bash
set -Eeuo pipefail

THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"
require "lib/ui.sh"
require "lib/core.sh"
require "lib/service.sh"
trap err_trap ERR

: "${SSHD_CFG:=/etc/ssh/sshd_config}"
: "${SSHD_DIR:=/etc/ssh/sshd_config.d}"
: "${DROPIN:=$SSHD_DIR/99-admin-kit.conf}"
: "${BACKUP:=$SSHD_CFG.admin-kit.bak}"

ssh_validate_syntax() {
  run_as_root sshd -t -f "$SSHD_CFG"
}

ssh_effective_root_login_disabled() {
  local effective
  effective="$(run_as_root sshd -T -f "$SSHD_CFG" 2>/dev/null)" || return 1
  awk '
    tolower($1) == "permitrootlogin" && !found {
      found = 1
      valid = (tolower($2) == "no")
    }
    END { exit !(found && valid) }
  ' <<< "$effective"
}

ssh_reload_service() {
  service_reload_or_restart ssh || service_reload_or_restart sshd
}

rollback_ssh_config() {
  local transaction_dir="$1"
  local dropin_existed="$2"
  local directory_existed="$3"
  local rollback_failed=0

  run_as_root cp -a "$transaction_dir/main.before" "$SSHD_CFG" || rollback_failed=1

  if [[ "$dropin_existed" -eq 1 ]]; then
    run_as_root cp -a "$transaction_dir/dropin.before" "$DROPIN" || rollback_failed=1
  else
    run_as_root rm -f "$DROPIN" || rollback_failed=1
  fi

  if [[ "$directory_existed" -eq 0 ]]; then
    run_as_root rmdir "$SSHD_DIR" 2>/dev/null || true
  fi

  if [[ "$rollback_failed" -ne 0 ]]; then
    echo_error "SSH rollback was incomplete. Inspect $SSHD_CFG and $DROPIN before reloading SSH."
    return 1
  fi

  echo_info "Previous SSH configuration restored."
}

apply_ssh_root_lockdown() {
  local transaction_dir include_target new_dropin
  local dropin_existed=0 directory_existed=0

  if [[ ! -f "$SSHD_CFG" ]]; then
    echo_error "SSH configuration not found: $SSHD_CFG"
    return 1
  fi

  transaction_dir="$(umask 077 && mktemp -d "${TMPDIR:-/tmp}/admin-kit.ssh.XXXXXX")" || {
    echo_error "Could not create SSH transaction directory."
    return 1
  }
  include_target="$SSHD_DIR/*.conf"
  new_dropin="$transaction_dir/new-dropin"

  [[ -d "$SSHD_DIR" ]] && directory_existed=1
  [[ -f "$DROPIN" ]] && dropin_existed=1

  if ! run_as_root cp -a "$SSHD_CFG" "$transaction_dir/main.before"; then
    run_as_root rm -rf "$transaction_dir" || true
    echo_error "Could not preserve the current SSH configuration."
    return 1
  fi
  if [[ "$dropin_existed" -eq 1 ]] \
    && ! run_as_root cp -a "$DROPIN" "$transaction_dir/dropin.before"; then
    run_as_root rm -rf "$transaction_dir" || true
    echo_error "Could not preserve the current SSH drop-in."
    return 1
  fi

  if [[ ! -f "$BACKUP" ]] \
    && ! run_as_root cp -a "$SSHD_CFG" "$BACKUP"; then
    run_as_root rm -rf "$transaction_dir" || true
    echo_error "Could not create the permanent SSH backup: $BACKUP"
    return 1
  fi

  if ! run_as_root mkdir -p "$SSHD_DIR"; then
    rollback_ssh_config "$transaction_dir" "$dropin_existed" "$directory_existed" || true
    run_as_root rm -rf "$transaction_dir" || true
    return 1
  fi

  if ! awk -v include_path="$include_target" \
    '$1 == "Include" && $2 == include_path { found = 1 } END { exit !found }' \
    "$SSHD_CFG"; then
    if ! printf '\nInclude %s\n' "$include_target" | run_as_root tee -a "$SSHD_CFG" >/dev/null; then
      rollback_ssh_config "$transaction_dir" "$dropin_existed" "$directory_existed" || true
      run_as_root rm -rf "$transaction_dir" || true
      return 1
    fi
  fi

  printf '%s\n' \
    '# Managed by admin-kit' \
    'PermitRootLogin no' > "$new_dropin"
  if ! run_as_root install -m 0644 "$new_dropin" "$DROPIN"; then
    rollback_ssh_config "$transaction_dir" "$dropin_existed" "$directory_existed" || true
    run_as_root rm -rf "$transaction_dir" || true
    return 1
  fi

  if ! ssh_validate_syntax; then
    echo_error "SSH configuration syntax validation failed."
    rollback_ssh_config "$transaction_dir" "$dropin_existed" "$directory_existed" || true
    run_as_root rm -rf "$transaction_dir" || true
    return 1
  fi

  if ! ssh_effective_root_login_disabled; then
    echo_error "Effective SSH configuration does not disable root login."
    rollback_ssh_config "$transaction_dir" "$dropin_existed" "$directory_existed" || true
    run_as_root rm -rf "$transaction_dir" || true
    return 1
  fi

  if ! ssh_reload_service; then
    echo_error "SSH service reload failed."
    rollback_ssh_config "$transaction_dir" "$dropin_existed" "$directory_existed" || true
    if ! ssh_reload_service; then
      echo_error "SSH service could not reload the restored configuration. Check the service immediately."
    fi
    run_as_root rm -rf "$transaction_dir" || true
    return 1
  fi

  run_as_root rm -rf "$transaction_dir" || true
  echo_success "Root SSH login disabled via $DROPIN."
}

main() {
  echo_info "This disables SSH root login by writing: $DROPIN"
  echo_info "It also creates a one-time backup: $BACKUP"
  echo_info "Make sure you have a sudo-capable non-root user first."

  menu_confirm "Proceed?"

  if ! has_sudo_user; then
    echo_error "No non-root sudo user detected (groups: sudo/wheel)."
    exit 1
  fi

  need_sudo || exit 1
  apply_ssh_root_lockdown
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

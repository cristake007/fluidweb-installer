#!/usr/bin/env bash
set -Eeuo pipefail

THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"
require "lib/ui.sh"
require "lib/core.sh"
require "lib/pkg.sh"
require "lib/validate.sh"
require "lib/workflow.sh"
trap err_trap ERR

: "${UFW_BIN:=/usr/sbin/ufw}"
SSH_PORT="22"
WEB="Y"

ufw_available() {
  [[ -x "$UFW_BIN" ]] || command_exists ufw
}

ufw_run() {
  run_as_root "$UFW_BIN" "$@"
}

ufw_status_verbose() {
  ufw_run status verbose
}

ufw_rule_exists() {
  local rule="$1"
  local added_rules
  added_rules="$(ufw_run show added 2>/dev/null)" || return 1
  grep -Fxq "ufw allow $rule" <<< "$added_rules"
}

ufw_state_matches_request() {
  local status
  status="$(ufw_status_verbose 2>/dev/null)" || return 1

  grep -Fq 'Status: active' <<< "$status" || return 1
  grep -Fq 'Default: deny (incoming), allow (outgoing)' <<< "$status" || return 1
  ufw_rule_exists "${SSH_PORT}/tcp" || return 1

  if [[ "$WEB" =~ ^[Yy]$ ]]; then
    ufw_rule_exists "80/tcp" || return 1
    ufw_rule_exists "443/tcp" || return 1
  fi
}

check_installed() {
  ufw_available && ufw_state_matches_request
}

check_conflicts() {
  validate_port "$SSH_PORT"
}

install_step() {
  if ! ufw_available; then
    apt_update || return 1
    apt_install ufw || return 1
    wf_mark_changed "Installed UFW"
  fi

  ufw_run default deny incoming >/dev/null || return 1
  ufw_run default allow outgoing >/dev/null || return 1
  wf_mark_changed "Set safe UFW default policies"

  if ! ufw_rule_exists "${SSH_PORT}/tcp"; then
    ufw_run allow "${SSH_PORT}/tcp" >/dev/null || return 1
    wf_mark_changed "Allowed SSH ${SSH_PORT}/tcp"
  fi

  if [[ "$WEB" =~ ^[Yy]$ ]]; then
    if ! ufw_rule_exists "80/tcp"; then
      ufw_run allow 80/tcp >/dev/null || return 1
      wf_mark_changed "Allowed HTTP 80/tcp"
    fi
    if ! ufw_rule_exists "443/tcp"; then
      ufw_run allow 443/tcp >/dev/null || return 1
      wf_mark_changed "Allowed HTTPS 443/tcp"
    fi
  fi

  # Enabling happens only after the SSH and requested web rules exist.
  ufw_run --force enable >/dev/null || return 1
}

verify_step() {
  check_installed
}

summary_step() {
  wf_default_summary "$1" "$2"
  ufw_status_verbose
}

ssh_effective_config() {
  run_as_root sshd -T
}

detect_ssh_port() {
  local effective detected
  effective="$(ssh_effective_config 2>/dev/null)" || {
    printf '22\n'
    return 0
  }
  detected="$(awk 'tolower($1) == "port" && $2 ~ /^[0-9]+$/ { print $2; exit }' <<< "$effective")"
  if validate_port "$detected"; then
    printf '%s\n' "$detected"
  else
    printf '22\n'
  fi
}

main() {
  local detected_port

  need_sudo || exit 1
  echo_info "UFW basic setup (idempotent safe defaults)."
  menu_confirm "Do you want to continue?"

  detected_port="$(detect_ssh_port)"
  while true; do
    read -r -p "SSH port [$detected_port]: " SSH_PORT
    SSH_PORT="${SSH_PORT:-$detected_port}"
    validate_port "$SSH_PORT" && break
    echo_error "Invalid port. Enter a value between 1 and 65535."
  done

  read -r -p "Allow HTTP+HTTPS (80/443)? (Y/n): " WEB
  WEB="${WEB:-Y}"
  run_install_workflow "ufw" check_installed check_conflicts install_step summary_step verify_step
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

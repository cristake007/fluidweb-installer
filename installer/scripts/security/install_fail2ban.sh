#!/usr/bin/env bash
set -Eeuo pipefail
IFS=$'\n\t'

THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=../bootstrap.sh
source "$THIS_DIR/../bootstrap.sh"

require "lib/log.sh"
require "lib/ui.sh"
require "lib/core.sh"
require "lib/pkg.sh"
require "lib/service.sh"
require "lib/workflow.sh"

trap err_trap ERR

need_sudo || exit 1

readonly JAIL_DIR="/etc/fail2ban/jail.d"
readonly JAIL_FILE="$JAIL_DIR/00-admin-kit-sshd.conf"

is_fail2ban_operational() {
    service_is_active fail2ban &&
        run_as_root fail2ban-client ping >/dev/null 2>&1 &&
        run_as_root fail2ban-client status sshd >/dev/null 2>&1
}

wait_for_fail2ban() {
    local attempt

    echo_info "Waiting for Fail2Ban to become operational..."

    for ((attempt = 1; attempt <= 20; attempt++)); do
        if is_fail2ban_operational; then
            echo_success "Fail2Ban is operational."
            return 0
        fi

        sleep 1
    done

    echo_error "Fail2Ban did not become operational within 20 seconds."

    echo_error "Service status:"
    run_as_root systemctl status fail2ban \
        --no-pager \
        --full >&2 || true

    echo_error "Recent Fail2Ban journal entries:"
    run_as_root journalctl \
        --unit fail2ban \
        --no-pager \
        --lines 100 >&2 || true

    return 1
}

check_installed() {
    apt_package_installed fail2ban &&
        [[ -f "$JAIL_FILE" ]] &&
        is_fail2ban_operational
}

check_conflicts() {
    return 0
}

install_step() {
    apt_update || return 1
    apt_install fail2ban python3-systemd || return 1

    run_as_root mkdir -p "$JAIL_DIR" || return 1

    run_as_root tee "$JAIL_FILE" >/dev/null <<'JAIL'
# Managed by admin-kit
[DEFAULT]
bantime  = 1h
findtime = 10m
maxretry = 5
backend  = systemd

[sshd]
enabled  = true
backend  = systemd
JAIL

    echo_info "Validating Fail2Ban configuration..."
    run_as_root fail2ban-client -t || return 1

    echo_info "Enabling Fail2Ban service..."
    run_as_root systemctl enable fail2ban || return 1

    # An explicit restart is required because apt may already have started
    # Fail2Ban before the admin-kit jail file was written.
    echo_info "Restarting Fail2Ban with the new configuration..."
    run_as_root systemctl restart fail2ban || return 1

    wait_for_fail2ban || return 1

    wf_mark_changed "Configured Fail2Ban SSH jail"
}

verify_step() {
    check_installed
}

summary_step() {
    wf_default_summary "$1" "$2"
    service_status_line fail2ban
    run_as_root fail2ban-client status sshd || true
}

main() {
    echo_info "This installs Fail2Ban, configures a basic SSH jail, and enables the service."

    menu_confirm "Proceed?"

    run_install_workflow \
        "fail2ban" \
        check_installed \
        check_conflicts \
        install_step \
        summary_step \
        verify_step
}

main "$@"
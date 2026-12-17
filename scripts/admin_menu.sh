#!/usr/bin/env bash
set -Eeuo pipefail

# Installer entry point: load libraries and pages, own terminal lifecycle.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/log.sh"
source "$SCRIPT_DIR/lib/ui.sh"
source "$SCRIPT_DIR/lib/docker.sh"
source "$SCRIPT_DIR/lib/requirements.sh"
source "$SCRIPT_DIR/lib/host_dependencies.sh"
source "$SCRIPT_DIR/lib/instance_config.sh"
source "$SCRIPT_DIR/lib/database.sh"
source "$SCRIPT_DIR/lib/application.sh"
source "$SCRIPT_DIR/lib/backend.sh"
source "$SCRIPT_DIR/lib/frontend.sh"
source "$SCRIPT_DIR/lib/production.sh"
source "$SCRIPT_DIR/lib/nginx.sh"
source "$SCRIPT_DIR/lib/reinstall.sh"
source "$SCRIPT_DIR/lib/lifecycle.sh"
source "$SCRIPT_DIR/lib/uninstall.sh"
source "$SCRIPT_DIR/lib/view_logs.sh"
source "$SCRIPT_DIR/lib/health.sh"
source "$SCRIPT_DIR/lib/backup.sh"
source "$SCRIPT_DIR/lib/orphan.sh"
source "$SCRIPT_DIR/lib/update.sh"
source "$SCRIPT_DIR/lib/admin.sh"

source "$SCRIPT_DIR/menus/installation.sh"
source "$SCRIPT_DIR/menus/configuration.sh"
source "$SCRIPT_DIR/menus/requirements.sh"
source "$SCRIPT_DIR/menus/logs.sh"
source "$SCRIPT_DIR/menus/health.sh"
source "$SCRIPT_DIR/menus/backup.sh"
source "$SCRIPT_DIR/menus/update.sh"
source "$SCRIPT_DIR/menus/management.sh"
source "$SCRIPT_DIR/menus/main.sh"

usage() {
  printf '%s\n' 'Usage: bash install.sh [--plain|--help]' \
    'System requirements, host dependencies, Development sources and the Production alpha image.'
}

case "${1:-}" in
  '') ;;
  --plain) export FLUIDWEB_PLAIN=1 ;;
  --help|-h) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
(( $# <= 1 )) || { usage >&2; exit 2; }

trap 'sudo_keepalive_stop; ui_end' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
ui_begin

main

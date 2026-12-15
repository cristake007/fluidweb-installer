#!/usr/bin/env bash

[[ -n "${__LIB_SERVICE_SH:-}" ]] && return 0
__LIB_SERVICE_SH=1

service_is_active() {
  systemctl is-active --quiet "$1" 2>/dev/null
}

service_enable_now() {
  run_as_root systemctl enable --now "$1"
}

service_reload_or_restart() {
  local service="$1"
  run_as_root systemctl reload "$service" 2>/dev/null \
    || run_as_root systemctl restart "$service"
}

service_status_line() {
  local service="$1"
  local active enabled
  active="$(systemctl is-active "$service" 2>/dev/null || true)"
  enabled="$(systemctl is-enabled "$service" 2>/dev/null || true)"
  [[ -n "$active" ]] || active="unknown"
  [[ -n "$enabled" ]] || enabled="unknown"
  echo_info "Status: ${active} | Enabled: ${enabled}"
}

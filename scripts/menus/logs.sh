#!/usr/bin/env bash
# Native Bash/ANSI log navigation. The normal terminal buffer provides scrollback.

logs_view_output() {
  local name="$1" directory="$2" environment="$3" kind="$4" service="$5" view="$6" rc=0
  printf '\n%b%s%b\n' "$CYAN" '============================================================' "$NC"
  ui_header_line "View logs / $name" "$GREEN"
  ui_header_line "$kind / $service"
  printf '%b%s%b\n\n' "$CYAN" '============================================================' "$NC"
  if [[ "$view" == live ]]; then
    echo_info 'Live logs | Ctrl+C to return'
  else
    echo_info 'Last 100 lines | Use terminal scrollback to review'
  fi
  printf '\n'
  logs_stream "$name" "$directory" "$environment" "$kind" "$service" "$view" || rc=$?
  printf '\n'
  if (( rc != 0 )); then echo_error 'Log reading failed or was interrupted.'; fi
  pause
  return 0
}

logs_open_view() {
  local rc=0
  # Leave the alternate buffer temporarily so long output can be scrolled.
  if (( UI_ALTERNATE )); then printf '\033[0m\033[?25h\033[?1049l'; fi
  # The existing foreground-operation boundary handles Ctrl+C in the child
  # without terminating the parent installer.
  set +e
  run_installation_flow logs_view_output "$@"
  rc=$?
  set -e
  if (( UI_ALTERNATE )); then printf '\033[?1049h\033[0m\033[?25h'; fi
  if (( rc != 0 && rc != 130 )); then
    echo_error 'Log viewer could not complete.'
    pause
  fi
  return 0
}

instance_logs_action() {
  local name="$1" directory="$2" environment="$3" kind service view
  local -a services
  while true; do
    ui_screen "Manage / $name / View logs" ''
    menu_select kind back 'installation|Installation logs' 'container|Container logs' 'back|Back' || return 0
    [[ "$kind" != back ]] || return 0
    while true; do
      ui_screen "View logs / $name / $kind" ''
      services=('database|Database')
      if [[ "$environment" == Development ]]; then
        services+=('backend|Backend' 'frontend|Frontend')
        if [[ "$kind" == installation ]]; then services+=('nginx|Nginx'); fi
      else
        services+=('production|Application')
      fi
      services+=('back|Back')
      menu_select service back "${services[@]}" || return 0
      [[ "$service" != back ]] || break
      if [[ "$kind" == installation ]]; then
        logs_open_view "$name" "$directory" "$environment" "$kind" "$service" recent
      else
        if ! select_docker_access; then pause; continue; fi
        ui_screen "View logs / $name / $service" ''
        menu_select view recent 'recent|Last 100 lines' 'live|Live logs' 'back|Back' || return 0
        [[ "$view" != back ]] || continue
        logs_open_view "$name" "$directory" "$environment" "$kind" "$service" "$view"
      fi
    done
  done
}

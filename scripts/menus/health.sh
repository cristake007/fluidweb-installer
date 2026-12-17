#!/usr/bin/env bash
# Health report: independent checks continue after failures. No repairs.
# One line per check, so the result and its menu fit on one screen. The reason
# is shown only for a check that did not pass.

health_row() {
  local label="$1" state="$2" detail="${3:-}" color=''
  case "$state" in
    OK) color="$GREEN"; detail='' ;;
    FAILED) color="$RED"; health_failed=$((health_failed + 1)) ;;
    WARNING) color="$YELLOW"; health_warnings=$((health_warnings + 1)) ;;
    SKIPPED) color="$YELLOW"; health_skipped=$((health_skipped + 1)) ;;
  esac
  printf '  %-23s %b%-9s%b %s\n' "$label" "$color" "[$state]" "$NC" "$detail"
}

health_container_report() {
  local label="$1" id="$2" state
  state="$(lifecycle_service_status "$id")"
  case "$state" in
    Healthy) health_row "$label" OK ;;
    Starting|Restarting|'Running (unchecked)') health_row "$label" WARNING "$state" ;;
    'Not provisioned') health_row "$label" SKIPPED 'Not installed' ;;
    *) health_row "$label" FAILED "$state" ;;
  esac
}

health_probe() {
  local label="$1" failure="$2"
  shift 2
  if "$@" >/dev/null 2>&1; then
    health_row "$label" OK
  else
    health_row "$label" FAILED "$failure"
  fi
}

health_application_api() {
  if ! health_backend_http "$1" live >/dev/null 2>&1; then
    health_row 'Application API' FAILED 'Not responding'
  elif ! health_backend_http "$1" ready >/dev/null 2>&1; then
    health_row 'Application API' FAILED 'Responds, but cannot use the database'
  else
    health_row 'Application API' OK
  fi
}

health_nginx_config_exists() {
  [[ -e "/etc/nginx/conf.d/fluidweb-$1.conf" || -L "/etc/nginx/conf.d/fluidweb-$1.conf" ]]
}

health_run_checks() {
  local name="$1" directory="$2" environment="$3" ids db='' backend='' frontend='' image=''
  if ! instance_slot_validate "$environment" "$name" "$directory" >/dev/null 2>&1 ||
     ! ids="$(lifecycle_verified_ids "$name" "$directory" "$environment" 2>/dev/null)"; then
    health_row 'Instance identity' FAILED 'Files or containers not verified'
    return 0
  fi
  if [[ "$ids" == absent ]]; then
    health_row 'Instance containers' SKIPPED 'Not installed'
    return 0
  fi
  health_row 'Instance identity' OK
  IFS='|' read -r db backend frontend <<< "$ids"
  health_container_report 'Database container' "$db"
  if [[ -n "$db" ]]; then
    health_probe 'Database login' 'Connection, login or role check failed' health_database_query "$db" "$directory"
  fi
  if [[ "$environment" == Development ]]; then
    health_container_report 'Backend container' "$backend"
    if [[ -n "$backend" ]]; then health_application_api "$backend"; fi
    health_container_report 'Frontend container' "$frontend"
    if [[ -n "$frontend" ]]; then health_probe 'Application page' 'Not available' health_frontend_http "$frontend"; fi
  else
    health_container_report 'Application container' "$backend"
    # Without the application there is nothing to reach through Nginx yet.
    [[ -n "$backend" ]] || return 0
    health_application_api "$backend"
    health_probe 'Application page' 'Not available' health_production_frontend_http "$backend"
  fi
  health_probe 'Nginx service' 'Not running' systemctl is-active --quiet nginx
  if health_nginx_config_exists "$name"; then
    health_probe 'Nginx site' 'Missing or changed configuration' health_nginx_vhost "$name" "$directory"
  elif [[ "$environment" == Production ]]; then
    health_row 'Nginx site' FAILED 'Not installed'
  else
    health_row 'Nginx site' SKIPPED 'Not installed'
  fi
  if ! domain="$(instance_conf_value "$directory/instance.conf" DOMAIN 2>/dev/null)" ||
     ! valid_instance_host "$environment" "$domain"; then
    domain=''
    health_row 'Instance address' FAILED 'Missing or invalid'
    return 0
  fi
  if [[ "$environment" == Development ]]; then
    if [[ -n "$frontend" ]]; then health_probe 'Page through Nginx' 'Not reachable' health_nginx_http "$domain" / angular; fi
    if [[ -n "$backend" ]]; then health_probe 'API through Nginx' 'Not reachable' health_nginx_http "$domain" /api/health/ready api; fi
  else
    image="$(production_saved_image "$directory" 2>/dev/null)" || image=''
    health_probe 'Page through Nginx' 'Not reachable' nginx_production_http_check "$domain" / angular "$image"
    health_probe 'API through Nginx' 'Not reachable' nginx_production_http_check "$domain" /api/health/ready api "$image"
  fi
}

health_run_report() {
  local domain='' health_failed=0 health_warnings=0 health_skipped=0 counts
  health_run_checks "$@"
  printf '\n'
  counts="$health_failed failed, $health_warnings warnings, $health_skipped skipped"
  if (( health_failed > 0 )); then
    echo_error "Health check: FAILED ($counts)"
  elif (( health_warnings > 0 || health_skipped > 0 )); then
    echo_info "Health check: INCOMPLETE ($counts)"
  else
    echo_success 'Health check: PASSED'
  fi
  if [[ -n "$domain" ]]; then printf '%s\n' "http://$domain (checked only from this server)"; fi
}

instance_health_action() {
  local name="$1" directory="$2" environment="$3" choice
  while true; do
    ui_screen "Manage / $name / Health check" ''
    if ! select_docker_access; then pause; return 0; fi
    # Clear an approval prompt so the report starts on a clean screen.
    ui_screen "Manage / $name / Health check" ''
    health_run_report "$name" "$directory" "$environment"
    printf '\n'
    menu_select choice back 'refresh|Run checks again' 'back|Back' || return 0
    [[ "$choice" != back ]] || return 0
  done
}

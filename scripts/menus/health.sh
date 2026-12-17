#!/usr/bin/env bash
# Health report: independent checks continue after failures. No repairs.

health_row() {
  local label="$1" state="$2" detail="$3" color=''
  case "$state" in
    OK) color="$GREEN" ;;
    FAILED) color="$RED"; health_failed=$((health_failed + 1)) ;;
    WARNING) color="$YELLOW"; health_warnings=$((health_warnings + 1)) ;;
    SKIPPED) color="$YELLOW"; health_skipped=$((health_skipped + 1)) ;;
  esac
  printf '  %-25s %b%-10s%b %s\n' "$label" "$color" "[$state]" "$NC" "$detail"
}

health_container_report() {
  local label="$1" id="$2" state
  state="$(lifecycle_service_status "$id")"
  case "$state" in
    Healthy) health_row "$label" OK "$state" ;;
    Starting|Restarting|'Running (unchecked)') health_row "$label" WARNING "$state" ;;
    'Not provisioned') health_row "$label" SKIPPED "$state" ;;
    *) health_row "$label" FAILED "$state" ;;
  esac
}

health_probe() {
  local label="$1" success="$2" failure="$3"
  shift 3
  if "$@" >/dev/null 2>&1; then
    health_row "$label" OK "$success"
  else
    health_row "$label" FAILED "$failure"
  fi
}

health_nginx_config_exists() {
  [[ -e "/etc/nginx/conf.d/fluidweb-$1.conf" || -L "/etc/nginx/conf.d/fluidweb-$1.conf" ]]
}

health_run_report() {
  local name="$1" directory="$2" environment="$3"
  local ids db='' backend='' frontend='' domain='' image=''
  local health_failed=0 health_warnings=0 health_skipped=0
  printf '%-22s %s\n\n' 'Environment:' "$environment" 'Instance:' "$name"
  printf '%b%s%b\n' "$UI_BOLD" 'Instance infrastructure' "$NC"
  if ! instance_slot_validate "$environment" "$name" "$directory" >/dev/null 2>&1 ||
     ! ids="$(lifecycle_verified_ids "$name" "$directory" "$environment" 2>/dev/null)"; then
    health_row 'Resource ownership' FAILED 'Instance configuration or Docker ownership could not be verified.'
    echo_error 'Health check: FAILED'
    echo_info 'No service probes were executed.'
    return 0
  fi
  if [[ "$ids" == absent ]]; then
    health_row 'Resource ownership' SKIPPED 'No provisioned Docker resources.'
    echo_info 'Health check: INCOMPLETE (no services available to check).'
    return 0
  fi
  health_row 'Resource ownership' OK 'Verified Docker project, network and database volume'
  IFS='|' read -r db backend frontend <<< "$ids"

  printf '\n%b%s%b\n' "$UI_BOLD" 'Database' "$NC"
  health_container_report 'PostgreSQL container' "$db"
  if [[ -n "$db" ]]; then
    health_probe 'Authenticated SQL' 'Application role and database verified' 'Connection, login or role check failed' health_database_query "$db" "$directory"
  else
    health_row 'Authenticated SQL' SKIPPED 'Database not provisioned'
  fi

  if [[ "$environment" == Development ]]; then
    printf '\n%b%s%b\n' "$UI_BOLD" 'Backend' "$NC"
    health_container_report 'Open Liberty container' "$backend"
    if [[ -n "$backend" ]]; then
      health_probe 'HTTP liveness' 'Java endpoint responded UP' 'Liveness endpoint unavailable' health_backend_http "$backend" live
      health_probe 'HTTP readiness' 'Java / JDBC connection verified' 'Readiness endpoint unavailable or DOWN' health_backend_http "$backend" ready
    else
      health_row 'HTTP liveness' SKIPPED 'Backend not provisioned'
      health_row 'HTTP readiness' SKIPPED 'Backend not provisioned'
    fi
    printf '\n%b%s%b\n' "$UI_BOLD" 'Frontend' "$NC"
    health_container_report 'Angular container' "$frontend"
    if [[ -n "$frontend" ]]; then
      health_probe 'Angular HTTP' 'Application entry page returned HTTP 200' 'Angular entry page unavailable' health_frontend_http "$frontend"
    else
      health_row 'Angular HTTP' SKIPPED 'Frontend not provisioned'
    fi
    printf '\n%b%s%b\n' "$UI_BOLD" 'Nginx / application access' "$NC"
    health_probe 'Nginx service' 'Host service active' 'Host service inactive or status unavailable' systemctl is-active --quiet nginx
    if health_nginx_config_exists "$name"; then
      health_probe 'Instance virtual host' 'Matches saved instance configuration' 'Missing, changed or unverifiable vhost' health_nginx_vhost "$name" "$directory"
    else
      health_row 'Instance virtual host' SKIPPED 'Not provisioned'
    fi
    if domain="$(instance_conf_value "$directory/instance.conf" DOMAIN 2>/dev/null)" && valid_instance_host Development "$domain"; then
      if [[ -n "$frontend" ]]; then
        health_probe 'Frontend routing' 'Nginx returned Angular entry page' 'HTTP routing to Angular failed' health_nginx_http "$domain" / angular
      else
        health_row 'Frontend routing' SKIPPED 'Frontend not provisioned'
      fi
      if [[ -n "$backend" ]]; then
        health_probe 'API routing' 'Nginx returned API readiness UP' 'HTTP routing to ready API failed' health_nginx_http "$domain" /api/health/ready api
      else
        health_row 'API routing' SKIPPED 'Backend not provisioned'
      fi
      printf '\n  %-25s %s\n' 'Application URL:' "http://$domain"
    else
      health_row 'Application address' FAILED 'Missing or invalid address'
    fi
  else
    printf '\n'
    health_container_report 'Production application' "$backend"
    if [[ -n "$backend" ]]; then
      health_probe 'HTTP liveness' 'Java endpoint responded UP' 'Liveness endpoint unavailable' health_backend_http "$backend" live
      health_probe 'HTTP readiness' 'Java / JDBC connection verified' 'Readiness endpoint unavailable or DOWN' health_backend_http "$backend" ready
      health_probe 'Angular shell' 'Application entry page returned HTTP 200' 'Application entry page unavailable' health_production_frontend_http "$backend"
    fi
    if [[ -n "$backend" ]]; then
      printf '\n%b%s%b\n' "$UI_BOLD" 'Nginx / public HTTP' "$NC"
      health_probe 'Nginx service' 'Host service active' 'Host service inactive or status unavailable' systemctl is-active --quiet nginx
      if health_nginx_config_exists "$name"; then
        health_probe 'Instance virtual host' 'Matches saved instance configuration' 'Missing, changed or unverifiable vhost' health_nginx_vhost "$name" "$directory"
      else
        health_row 'Instance virtual host' FAILED 'Vhost not provisioned'
      fi
      if domain="$(instance_conf_value "$directory/instance.conf" DOMAIN 2>/dev/null)" && valid_domain "$domain"; then
        image="$(production_saved_image "$directory" 2>/dev/null)" || image=''
        health_probe 'Angular routing' 'Nginx returned Angular entry page' 'HTTP routing to Angular failed' nginx_production_http_check "$domain" / angular "$image"
        health_probe 'API routing' 'Nginx returned Java/JDBC readiness UP' 'HTTP routing to ready API failed' nginx_production_http_check "$domain" /api/health/ready api "$image"
        printf '\n  %-25s %s\n' 'Application URL:' "http://$domain"
      else
        health_row 'Application address' FAILED 'Missing or invalid domain'
      fi
    fi
  fi

  printf '\n%b%s%b\n' "$CYAN" '------------------------------------------------------------' "$NC"
  if (( health_failed > 0 )); then
    echo_error 'Health check: FAILED'
  elif (( health_warnings > 0 || health_skipped > 0 )); then
    echo_info 'Health check: INCOMPLETE'
  else
    echo_success 'Health check: PASSED'
  fi
  printf 'Failed: %s  |  Warnings: %s  |  Skipped: %s\n' "$health_failed" "$health_warnings" "$health_skipped"
  if [[ "$environment" == Development ]]; then
    printf '%s\n' 'External network access and browser rendering are not verified.'
  fi
  printf '%s\n' 'Infrastructure checks only. Application schema is not checked.'
}

instance_health_action() {
  local name="$1" directory="$2" environment="$3" choice
  while true; do
    ui_screen "Manage / $name / Health check" ''
    if ! select_docker_access; then pause; return 0; fi
    if (( UI_ALTERNATE )); then printf '\033[0m\033[?25h\033[?1049l'; fi
    printf '\n%b%s%b\n' "$CYAN" '============================================================' "$NC"
    ui_header_line "Manage / $name / Health check" "$GREEN"
    printf '%b%s%b\n\n' "$CYAN" '============================================================' "$NC"
    health_run_report "$name" "$directory" "$environment"
    printf '\n'
    pause
    if (( UI_ALTERNATE )); then printf '\033[?1049h\033[0m\033[?25h'; fi
    ui_screen "Manage / $name / Health check" ''
    menu_select choice back 'refresh|Run checks again' 'back|Back' || return 0
    [[ "$choice" != back ]] || return 0
  done
}

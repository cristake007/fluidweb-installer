#!/usr/bin/env bash
# Installation orchestration, approval prompts and interrupt handling.
# Sourced by admin_menu.sh; do not execute directly.

# Ask only after a real permission failure. Password entry belongs to sudo itself.
select_docker_access() {
  local choice rc=0 purpose="${1:-}" message
  DOCKER_ACCESS=direct
  docker_access_probe direct || rc=$?
  case "$rc" in
    0|2) ;;
    3) echo_error 'Docker CLI is missing.'; return 1 ;;
    *) echo_error 'Local Docker daemon is unavailable; an existing daemon will not be restarted automatically.'; return 1 ;;
  esac
  if (( rc == 0 )) && { [[ -z "$purpose" ]] || (( EUID == 0 )); }; then return 0; fi
  if [[ "${2:-}" != approved ]]; then
    if [[ ! -t 0 || ! -t 1 ]] || ! type -P sudo >/dev/null 2>&1; then
      echo_error 'This operation requires interactive sudo approval.'
      return 1
    fi
    if (( rc == 2 )); then
      message='Approve sudo for Docker'
      [[ -z "$purpose" ]] || message="$message and $purpose"
    else
      message="Approve sudo for $purpose"
    fi
    printf '%s\n\n' "$message."
    menu_select choice back 'sudo|Use sudo' 'back|Cancel' || return 1
    [[ "$choice" == sudo ]] && sudo -v || return 1
  fi
  if (( rc == 2 )); then
    docker_access_probe sudo || { echo_error 'Docker is not accessible through sudo.'; return 1; }
    DOCKER_ACCESS=sudo
  fi
}

# UI only: show the package plan, obtain approval, then delegate to the library.
prepare_host_dependencies() {
  local mode="$1" plan choice log error approval_result="${2:-}"
  if ! plan="$(host_dependencies_plan "$mode" 2>&1)"; then
    echo_error "$plan"; return 1
  fi
  [[ -n "$plan" ]] || return 0
  ui_screen "Installation / Host Dependencies" ''
  printf '%s\n\n' 'The following missing packages will be installed using the configured APT repositories:'
  printf '%s\n\n' "$plan"
  printf '%s\n\n' 'Existing Docker installations will not be replaced. New packages may start their services.'
  if [[ -n "$approval_result" ]] && (( EUID != 0 )); then
    echo_info 'Approval also covers Docker, runtime registration and any Nginx setup for this installation.'
  fi
  menu_select choice back 'install|Install missing host dependencies' 'back|Cancel' || return 1
  [[ "$choice" == install ]] || return 130
  if (( EUID != 0 )); then
    if [[ ! -t 0 || ! -t 1 ]] || ! type -P sudo >/dev/null 2>&1 || ! sudo -v; then
      echo_error 'Installing host packages requires approved sudo access.'; return 1
    fi
  fi
  if [[ -n "$approval_result" ]]; then printf -v "$approval_result" '%s' approved; fi
  log="$(umask 077; mktemp /tmp/fluidweb-host-dependencies.XXXXXXXX.log)" || return 1
  ui_progress_init 'Host Dependencies'
  ui_progress_update 0 RUNNING
  if error="$(host_dependencies_install "$mode" "$plan" "$log" 2>&1)"; then
    ui_progress_update 0 OK
    ui_progress_end
    echo_info "Host package installation log: $log"
    return 0
  fi
  ui_progress_update 0 FAILED
  ui_progress_end
  echo_error "$error"
  echo_info "Host package installation log: $log"
  return 1
}

installation_prepare() {
  local mode="$1" name="$2" directory="$3" domain="$4" port="$5" error plan choice approval=none registered purpose=''
  local -a stages=('Linux / upstream validation' 'Host Dependencies' 'Docker daemon access' \
    'Instance configuration' 'Application source' 'Database' 'Backend' 'Frontend' \
    'Nginx virtual host' 'Platform health check')
  ui_screen "Installation / $mode" ''
  if ! error="$(instance_slot_candidate "$mode" "$name" "$directory" 2>&1)"; then
    echo_error "$error"; pause; return 0
  fi
  printf '%-22s %s\n' 'Instance:' "$name" 'Domain:' "$domain" \
    'Nginx upstream:' "127.0.0.1:$port" 'Runtime directory:' "$directory"
  printf '\n'
  if ! error="$(instance_validate "$mode" "$name" "$directory" "$domain" "$port" "$SCRIPT_DIR/.." plan 2>&1)"; then
    echo_error "$error"; pause; return 0
  fi
  if [[ "$(uname -s 2>/dev/null)" != Linux ]]; then
    echo_error 'Linux is required.'; pause; return 0
  fi
  local dependency_rc=0 dependency_approval=''
  prepare_host_dependencies "$mode" dependency_approval || dependency_rc=$?
  if (( dependency_rc == 130 )); then return 130; fi
  if (( dependency_rc != 0 )); then pause; return 0; fi
  if ! plan="$(instance_runtime_plan "$directory" "$name" 2>&1)"; then
    echo_error "$plan"; pause; return 0
  fi
  registered="$(instance_slot_path "$mode")" || { echo_error 'Runtime slot registry is unavailable.'; pause; return 0; }
  if [[ "$directory" != "$registered" ]] &&
     [[ -e "$registered" || -L "$registered" || -e "$(instance_slot_file "$mode")" ]]; then
    echo_error 'This environment already has a registered runtime. Use Manage installations.'
    pause; return 0
  fi
  purpose='runtime preparation and registration'
  purpose+=' and Nginx'
  if ! select_docker_access "$purpose" "$dependency_approval"; then pause; return 0; fi
  if ! error="$(host_dependencies_validate "$mode" "$DOCKER_ACCESS" 2>&1)"; then
    echo_error "$error"; pause; return 0
  fi
  if ! error="$(database_check_project "$name" 2>&1)"; then
    echo_error "Cannot use Docker project $name. $error"; pause; return 0
  fi
  if [[ "$plan" == sudo ]]; then approval=sudo; fi
  if ! instance_slot_register "$mode" "$name" "$directory"; then
    echo_error 'Could not register the runtime directory. No database was created.'
    pause; return 0
  fi
  if ! instance_prepare_runtime_path "$mode" "$name" "$directory" "$domain" "$port" "$SCRIPT_DIR/.." "$approval"; then
    echo_error 'Runtime directory preparation failed.'; pause; return 0
  fi
  if [[ "$mode" == Production ]]; then
    stages=('Linux / upstream validation' 'Host Dependencies' 'Docker daemon access' 'Instance configuration' 'Database' 'Alpha release image and HTTP/JDBC' 'Nginx HTTP virtual host' 'HTTP application checks')
  fi
  # All interactive prompts occur before progress begins, preserving row positions.
  ui_progress_init "${stages[@]}"
  local i
  for i in 0 1 2; do
    ui_progress_update "$i" RUNNING
    ui_progress_update "$i" OK
  done
  ui_progress_update 3 RUNNING
  if ! error="$(instance_prepare "$mode" "$name" "$directory" "$domain" "$port" "$SCRIPT_DIR/.." 2>&1)"; then
    ui_progress_update 3 FAILED
    ui_progress_end
    printf '\n'
    echo_error "$error"; pause; return 0
  fi
  ui_progress_update 3 OK
  local database_row=4
  if [[ "$mode" == Development ]]; then
    ui_progress_update 4 RUNNING
    if ! ui_progress_capture error 4 application_prepare "$directory"; then
      ui_progress_update 4 FAILED
      ui_progress_end
      echo_error "${error:-Application checkout failed. No database was created.}"
      pause; return 0
    fi
    ui_progress_update 4 OK
    database_row=5
  fi
  ui_progress_update "$database_row" RUNNING
  if ui_progress_capture error "$database_row" database_install "$name" "$directory" "$SCRIPT_DIR/.."; then
    ui_progress_update "$database_row" OK
    if [[ "$mode" == Development ]]; then
      install_development_application "$name" "$directory" "$SCRIPT_DIR/.." 6
    else
      ui_progress_update 5 RUNNING
      if ui_progress_capture error 5 production_install "$name" "$directory" "$SCRIPT_DIR/.."; then
        ui_progress_update 5 OK
        local production_row=6 operation
        for operation in nginx_install production_finalize; do
          ui_progress_update "$production_row" RUNNING
          if ui_progress_capture error "$production_row" "$operation" "$name" "$directory" "$SCRIPT_DIR/.."; then
            ui_progress_update "$production_row" OK
          else
            ui_progress_update "$production_row" FAILED
            ui_progress_end
            echo_error "${error:-Production HTTP routing failed. Runtime and database were preserved.}"
            printf '\n'; pause; return 0
          fi
          production_row=$((production_row + 1))
        done
        ui_progress_end
        show_installation_summary "$name" "$directory" Production
      else
        ui_progress_update 5 FAILED
        ui_progress_end
        echo_error "${error:-Production image provisioning failed. Runtime and database were preserved.}"
      fi
    fi
  else
    ui_progress_update "$database_row" FAILED
    ui_progress_end
    printf '\n'
    echo_error "${error:-Database installation failed. Runtime files were preserved.}"
  fi
  printf '\n'
  pause
}

# Presentation only. Called after the corresponding infrastructure checks pass.
show_installation_summary() {
  local name="$1" directory="$2" mode="$3" domain access image
  printf '\n%b%s%b\n' "$CYAN" '------------------------------------------------------------' "$NC"
  if [[ "$mode" == Development ]]; then
    ui_header_line 'INSTALLATION COMPLETE' "$GREEN"
  else
    ui_header_line 'ALPHA APPLICATION READY' "$GREEN"
  fi
  printf '%b%s%b\n\n' "$CYAN" '------------------------------------------------------------' "$NC"

  printf '%b%s%b\n' "$UI_BOLD" 'Installation details' "$NC"
  printf '  %-20s %s\n' 'Environment:' "$mode" 'Instance:' "$name" 'Runtime directory:' "$directory"

  if [[ "$mode" == Development ]]; then
    domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)" || return 1
    if instance_is_local_host "$domain"; then access='Localhost'; else access='Public IP / domain'; fi
    printf '\n%b%s%b\n' "$UI_BOLD" 'Application access' "$NC"
    printf '  %-20s %b%s%b\n' 'Application URL:' "$GREEN" "http://$domain" "$NC"
    printf '  %-20s %s\n' 'Access mode:' "$access"
    printf '  %-20s %b%s%b\n' 'HTTP routing:' "$GREEN" 'Verified' "$NC"
  fi

  printf '\n%b%s%b\n' "$UI_BOLD" 'Configuration & logs' "$NC"
  printf '  %-20s %s\n' 'Configuration:' "$directory/instance.conf" 'Database:' "$directory/database.log"
  if [[ "$mode" == Development ]]; then
    printf '  %-20s %s\n' 'Backend:' "$directory/backend.log" 'Frontend:' "$directory/frontend.log" 'Nginx:' "$directory/nginx.log"
  else
    printf '  %-20s %s\n' 'Application:' "$directory/production.log" 'Nginx:' "$directory/nginx.log"
  fi

  printf '\n%b%s%b\n' "$UI_BOLD" 'Next steps' "$NC"
  if [[ "$mode" == Development ]]; then
    printf '  %s\n' 'Open the application URL in your browser.'
    if [[ "$access" != Localhost ]]; then
      printf '  %s\n' 'External access depends on firewall and network settings.'
    fi
    printf '  %b%s%b\n' "$YELLOW" 'Application schema is not initialized yet.' "$NC"
  else
    domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)" || return 1
    printf '  %-20s %s\n' 'Application URL:' "http://$domain"
    # Show the image this instance actually saved, not the installer default.
    if image="$(production_saved_image "$directory" 2>/dev/null)"; then
      printf '  %-20s %s\n' 'Release image:' "${image%@*} (sha256:$(cut -c1-12 <<< "${image##*@sha256:}"))"
    else
      printf '  %-20s %s\n' 'Release image:' 'unknown (production.env could not be verified)'
    fi
    printf '  %b%s%b\n' "$YELLOW" 'Public HTTP is active. Configure HTTPS on an external reverse proxy before handling sensitive traffic.' "$NC"
    printf '  %b%s%b\n' "$YELLOW" 'Application schema and administrator setup are not available yet.' "$NC"
  fi
  printf '\n%b%s%b\n' "$CYAN" '------------------------------------------------------------' "$NC"
}

# Shared remaining stages for New installation and Clean reinstall.
install_development_application() {
  local name="$1" directory="$2" root="$3" row="$4" error operation
  for operation in backend_install frontend_install nginx_install platform_health_check; do
    ui_progress_update "$row" RUNNING
    if ui_progress_capture error "$row" "$operation" "$name" "$directory" "$root"; then
      ui_progress_update "$row" OK
    else
      ui_progress_update "$row" FAILED
      ui_progress_end
      printf '\n'
      echo_error "${error:-Installation stage failed. See operation logs in $directory.}"
      printf '%-22s %s\n' 'Configuration:' "$directory/instance.conf" 'Database log:' "$directory/database.log"
      return 0
    fi
    row=$((row + 1))
  done
  ui_progress_end
  show_installation_summary "$name" "$directory" Development
}

# Keep the root menu alive when the foreground installation flow receives SIGINT.
# The child owns cancellation; only the parent owns the alternate screen.
run_installation_flow() {
  local rc
  trap ':' INT
  (
    set -e
    trap - EXIT
    trap 'exit 130' INT
    "$@"
  )
  rc=$?
  trap 'exit 130' INT
  if (( UI_ALTERNATE )); then printf '\033[0m\033[?25h'; fi
  return "$rc"
}

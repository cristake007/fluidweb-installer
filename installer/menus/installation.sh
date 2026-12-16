#!/usr/bin/env bash
# Installation orchestration, approval prompts and interrupt handling.
# Sourced by admin_menu.sh; do not execute directly.

# Ask only after a real permission failure. Password entry belongs to sudo itself.
select_docker_access() {
  local choice rc=0
  DOCKER_ACCESS=direct
  docker_access_probe direct || rc=$?
  case "$rc" in
    0) return 0 ;;
    2)
      if [[ ! -t 0 || ! -t 1 ]] || ! type -P sudo >/dev/null 2>&1; then
        echo_error 'Docker access denied; interactive sudo is unavailable.'
        return 1
      fi
      echo_info 'The current user cannot access the local Docker daemon.'
      printf '%s\n\n' 'Use sudo for Docker commands in this installation session?'
      menu_select choice back 'sudo|Use sudo for Docker' 'back|Cancel' || return 1
      [[ "$choice" == sudo ]] || return 1
      if sudo -v && docker_access_probe sudo; then
        DOCKER_ACCESS=sudo
        return 0
      fi
      echo_error 'Docker is not accessible through sudo.'
      return 1 ;;
    3) echo_error 'Docker CLI is missing.'; return 1 ;;
    *) echo_error 'Local Docker daemon is unavailable; an existing daemon will not be restarted automatically.'; return 1 ;;
  esac
}

# UI only: show the package plan, obtain approval, then delegate to the library.
prepare_host_dependencies() {
  local mode="$1" plan choice log error
  if ! plan="$(host_dependencies_plan "$mode" 2>&1)"; then
    echo_error "$plan"; return 1
  fi
  [[ -n "$plan" ]] || return 0
  ui_screen "Installation / Host Dependencies" ''
  printf '%s\n\n' 'The following missing packages will be installed using the configured APT repositories:'
  printf '%s\n\n' "$plan"
  printf '%s\n\n' 'Existing Docker installations will not be replaced. New packages may start their services.'
  menu_select choice back 'install|Install missing host dependencies' 'back|Cancel' || return 1
  [[ "$choice" == install ]] || return 130
  if (( EUID != 0 )); then
    if [[ ! -t 0 || ! -t 1 ]] || ! type -P sudo >/dev/null 2>&1 || ! sudo -v; then
      echo_error 'Installing host packages requires approved sudo access.'; return 1
    fi
  fi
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
  local mode="$1" name="$2" directory="$3" domain="$4" port="$5" error plan choice approval=none
  local -a stages=('Linux / upstream validation' 'Host Dependencies' 'Docker daemon access' \
    'Instance configuration' 'Database' 'Backend' 'Frontend' \
    'Nginx virtual host' 'Platform health check')
  ui_screen "Installation / $mode" ''
  if ! error="$(instance_slot_validate "$mode" "$name" "$directory" 2>&1)"; then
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
  local dependency_rc=0
  prepare_host_dependencies "$mode" || dependency_rc=$?
  if (( dependency_rc == 130 )); then return 130; fi
  if (( dependency_rc != 0 )); then pause; return 0; fi
  if ! select_docker_access; then pause; return 0; fi
  if ! error="$(host_dependencies_validate "$mode" "$DOCKER_ACCESS" 2>&1)"; then
    echo_error "$error"; pause; return 0
  fi
  if ! error="$(database_check_project "$name" 2>&1)"; then
    echo_error "Cannot use Docker project $name. $error"; pause; return 0
  fi
  if ! plan="$(instance_runtime_plan "$directory" "$name" 2>&1)"; then
    echo_error "$plan"; pause; return 0
  fi
  if [[ "$plan" == sudo ]]; then
    if [[ ! -t 0 || ! -t 1 ]] || ! type -P sudo >/dev/null 2>&1; then
      echo_error 'Runtime preparation requires interactive sudo. Choose a writable runtime parent.'
      pause; return 0
    fi
    echo_info 'The runtime parent is missing or not writable by the current user.'
    printf '%s\n\n' "Prepare $directory using sudo?" 
    menu_select choice back 'sudo|Prepare runtime directory with sudo' 'back|Cancel' || return 0
    [[ "$choice" == sudo ]] || return 130
    approval=sudo
  fi
  # sudo owns password entry; do not capture its interactive output or password.
  if ! instance_prepare_runtime_path "$mode" "$name" "$directory" "$domain" "$port" "$SCRIPT_DIR/.." "$approval"; then
    echo_error 'Runtime directory preparation failed.'; pause; return 0
  fi
  if [[ "$mode" == Development ]] && ! approve_nginx_access; then pause; return 0; fi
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
  ui_progress_update 4 RUNNING
  if ui_progress_capture error 4 database_install "$name" "$directory" "$SCRIPT_DIR/.."; then
    ui_progress_update 4 OK
    if [[ "$mode" == Development ]]; then
      install_development_application "$name" "$directory" "$SCRIPT_DIR/.." 5
    else
      ui_progress_end
      printf '\n'
      echo_success 'PostgreSQL 18.7 is ready.'
      echo_info 'Production application image is not available yet. No application build was attempted.'
    fi
    printf '%s\n' "Configuration: $directory/instance.conf" "Database log: $directory/database.log"
  else
    ui_progress_update 4 FAILED
    ui_progress_end
    printf '\n'
    echo_error "${error:-Database installation failed. Runtime files were preserved.}"
  fi
  printf '\n'
  pause
}

# Nginx host changes require explicit authorization for a standard operator.
approve_nginx_access() {
  local choice message="${1:-Approve installing or updating the instance Nginx vhost on port 80.}"
  (( EUID != 0 )) || return 0
  if [[ ! -t 0 || ! -t 1 ]] || ! type -P sudo >/dev/null 2>&1; then
    echo_error 'Nginx configuration requires interactive sudo approval.'
    return 1
  fi
  ui_screen 'Installation / Nginx access' ''
  echo_info "$message"
  menu_select choice back 'sudo|Use sudo for Nginx' 'back|Cancel' || return 1
  [[ "$choice" == sudo ]] && sudo -v
}

# Shared remaining stages for New installation and Clean reinstall.
install_development_application() {
  local name="$1" directory="$2" root="$3" row="$4" error operation domain
  for operation in backend_install frontend_install nginx_install platform_health_check; do
    ui_progress_update "$row" RUNNING
    if ui_progress_capture error "$row" "$operation" "$name" "$directory" "$root"; then
      ui_progress_update "$row" OK
    else
      ui_progress_update "$row" FAILED
      ui_progress_end
      printf '\n'
      echo_error "${error:-Installation stage failed. See operation logs in $directory.}"
      return 0
    fi
    row=$((row + 1))
  done
  ui_progress_end
  printf '\n'
  echo_success 'Development infrastructure is ready.'
  domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)"
  printf '%s\n' "Application URL: http://$domain" \
    "Backend log: $directory/backend.log" "Frontend log: $directory/frontend.log" "Nginx log: $directory/nginx.log" \
    'Host HTTP routing verified. External firewall/DNS access is not verified. Application schema is not initialized.'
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

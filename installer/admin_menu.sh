#!/usr/bin/env bash
set -Eeuo pipefail

# Host inventory, configuration, PostgreSQL and Development backend provisioning.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/log.sh"
source "$SCRIPT_DIR/lib/ui.sh"
source "$SCRIPT_DIR/lib/docker.sh"
source "$SCRIPT_DIR/lib/requirements.sh"
source "$SCRIPT_DIR/lib/host_dependencies.sh"
source "$SCRIPT_DIR/lib/instance_config.sh"
source "$SCRIPT_DIR/lib/database.sh"
source "$SCRIPT_DIR/lib/backend.sh"
source "$SCRIPT_DIR/lib/reinstall.sh"

usage() {
  printf '%s\n' 'Usage: bash install.sh [--plain|--help]' \
    'System requirements, host dependencies, instance configuration, PostgreSQL and Development backend.'
}

case "${1:-}" in
  '') ;;
  --plain) export FLUIDWEB_PLAIN=1 ;;
  --help|-h) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac
(( $# <= 1 )) || { usage >&2; exit 2; }

trap ui_end EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
ui_begin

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
  if error="$(database_install "$name" "$directory" "$SCRIPT_DIR/.." 2>&1)"; then
    ui_progress_update 4 OK
    if [[ "$mode" == Development ]]; then
      ui_progress_update 5 RUNNING
      if error="$(backend_install "$name" "$directory" "$SCRIPT_DIR/.." 2>&1)"; then
        ui_progress_update 5 OK
        ui_progress_end
        printf '\n'
        echo_success 'PostgreSQL and Development backend are ready.'
        printf '%s\n' "Backend log: $directory/backend.log" \
          'Frontend and Nginx are not installed yet. Application schema is not initialized.'
      else
        ui_progress_update 5 FAILED
        ui_progress_end
        printf '\n'
        echo_error "$error"
      fi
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

new_installation_flow() {
  local mode name directory port domain url default_port choice previous_name default_directory error
  ui_screen 'New Installation / Environment' ''
  printf '%s\n\n' 'Select the environment to configure.'
  menu_select mode development \
    'development|Development - editable sources, automatic reload' \
    'production|Production - versioned release' 'back|Back' || return 0
  case "$mode" in
    back) return 0 ;;
    development) mode=Development; name=fluidweb-dev; default_port=8080; domain=fluidweb.localhost ;;
    production) mode=Production; name=fluidweb-prod; default_port=8081; domain='' ;;
  esac
  directory="/opt/fluidweb/$name"
  port=''
  while true; do
    ui_screen "New Installation / $mode / Configuration" ''
    printf '%s\n\n' 'Press Enter to accept a default; type :back in any field to go back.'
    previous_name="$name"
    ui_field name 'Instance name' "$name" || return 0
    if [[ ! "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ ]]; then
      echo_error 'Use 2-63 lowercase letters, digits, hyphens or underscores; start with a letter.'
      name="$previous_name"
      pause
      continue
    fi
    default_directory="$directory"
    if [[ "$directory" == "/opt/fluidweb/$previous_name" ]]; then
      default_directory="/opt/fluidweb/$name"
    fi
    ui_field directory 'Runtime directory' "$default_directory" || return 0
    ui_field domain 'Domain (Nginx server name)' "$domain" || return 0
    if ! valid_domain "$domain"; then
      echo_error 'Enter a domain such as fluidweb.localhost or fluidweb.example.com, without scheme, path or port.'
      domain=''
      pause
      continue
    fi
    domain="${domain,,}"
    # Refresh the suggestion immediately before prompting, not from stale inventory.
    if [[ -z "$port" ]] || ! requirements_port "$port"; then
      if ! port="$(requirements_find_free_port "$default_port")"; then
        port=''
        echo_info 'No free upstream port could be verified automatically; enter a port manually.'
      fi
    fi
    ui_field port 'Local frontend upstream port' "$port" || return 0
    if [[ ! "$port" =~ ^[0-9]{1,5}$ ]] || (( 10#$port < 1024 || 10#$port > 65535 )); then
      echo_error 'Enter an upstream port between 1024 and 65535.'
      port=''
      pause
      continue
    fi
    port=$((10#$port))
    if ! error="$(instance_validate "$mode" "$name" "$directory" "$domain" "$port" "$SCRIPT_DIR/.." plan 2>&1)"; then
      echo_error "$error"
      pause
      continue
    fi
    if [[ "$mode" == Development ]]; then
      url="http://$domain"
    else
      url="https://$domain (TLS configuration pending)"
    fi
    ui_screen "New Installation / $mode / Review" ''
    printf '%-22s %s\n' 'Environment:' "$mode" 'Instance:' "$name" \
      'Runtime directory:' "$directory" 'Domain:' "$domain" \
      'Frontend upstream:' "127.0.0.1:$port" 'Application URL:' "$url" \
      'Reverse proxy:' 'Nginx (host)' 'Database:' 'PostgreSQL 18.7 (internal)' \
      'Backend:' 'PHP / Symfony' 'Frontend:' 'Angular / NG-ZORRO'
    printf '\n%s\n\n' 'Install prepares host dependencies and the currently implemented infrastructure; the application schema is not initialized yet.'
    menu_select choice install \
      'install|Install' 'edit|Edit configuration' 'back|Back' || return 0
    case "$choice" in
      back) return 0 ;;
      edit) continue ;;
      install) installation_prepare "$mode" "$name" "$directory" "$domain" "$port"; return 0 ;;
    esac
  done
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

show_requirement_rows() {
  local report="$1" label status detail color
  while IFS=$'\t' read -r label status detail; do
    case "$label" in
      Bash|Privileges) continue ;;
    esac
    case "$status" in
      OK|FOUND|FREE) color="$GREEN" ;;
      MISSING|UNKNOWN|LISTENING) color="$YELLOW" ;;
      UNSUPPORTED|BUSY|DENIED|UNAVAILABLE) color="$RED" ;;
      *) color="$NC" ;;
    esac
    printf '%-23s %b%-13s%b %s\n' "$label" "$color" "[$status]" "$NC" "$detail"
  done <<< "$report"
}

show_requirement_section() {
  local title="$1" collector="$2"
  printf '%b%s%b\n\n' "$UI_BOLD" "$title" "$NC"
  show_requirement_rows "$("$collector")"
  printf '\n'
}

show_requirements() {
  local choice
  while true; do
    ui_screen 'System Requirements' ''
    show_requirement_section 'System' requirements_collect_system
    show_requirement_section 'Resources' requirements_collect_resources
    show_requirement_section 'Network & Ports' requirements_default_ports
    show_requirement_section 'Host Dependencies' requirements_collect_dependencies
    menu_select choice back 'check|Refresh checks' 'back|Back' || return 0
    [[ "$choice" != back ]] || return 0
  done
}

show_diagnostics() {
  ui_screen 'Diagnostics'
  printf '%-25s %s\n' 'Docker connectivity' 'Not checked' \
    'Instance discovery' 'Not checked' 'Host Nginx / vhost' 'Not checked' 'Frontend / API health' 'Not checked' \
    'Database readiness' 'Not checked' 'Installer logs' 'Not available in preview'
  printf '\n'
  local choice
  menu_select choice back 'check|Preview diagnostic run' 'back|Back' || return 0
  if [[ "$choice" == check ]]; then ui_preview_action; fi
}

clean_reinstall_action() {
  local name="$1" directory="$2" environment="$3" confirmation='' error state root
  root="$(realpath -e -- "$SCRIPT_DIR/..")" || return 0
  ui_screen "Manage / $name / Clean reinstall" ''
  if [[ "$environment" != Development ]] || ! reinstall_check_runtime "$name" "$directory" "$root"; then
    echo_error 'Only verified Development instances can be reinstalled.'
    pause; return 0
  fi
  if ! select_docker_access; then pause; return 0; fi
  if ! state="$(reinstall_check_resources "$name" "$directory" 2>&1)"; then
    echo_error 'Docker resource ownership could not be verified. No changes were made.'
    pause; return 0
  fi
  printf '%-22s %s\n' 'Instance:' "$name" 'Runtime directory:' "$directory" 'Database:' 'PostgreSQL 18.7 (internal)'
  echo_info 'All data in this Development database will be deleted. Installed infrastructure will be recreated.'
  printf '%s\n\n' 'Instance settings, secrets, source files and other projects are preserved.'
  ui_field confirmation "Type $name to confirm" '' || return 0
  if [[ "$confirmation" != "$name" ]]; then
    echo_info 'Clean reinstall canceled.'; pause; return 0
  fi
  ui_progress_init 'Clean reinstall / PostgreSQL' 'Backend'
  ui_progress_update 0 RUNNING
  if error="$(database_reinstall "$name" "$directory" "$root" "$confirmation" 2>&1)"; then
    ui_progress_update 0 OK
    ui_progress_update 1 RUNNING
    if error="$(backend_install "$name" "$directory" "$root" 2>&1)"; then
      ui_progress_update 1 OK
      ui_progress_end
      echo_success 'Development PostgreSQL and backend are ready.'
    else
      ui_progress_update 1 FAILED
      ui_progress_end
      echo_error "$error"
    fi
  else
    ui_progress_update 0 FAILED
    ui_progress_end
    echo_error "${error:-Clean reinstall failed. No automatic cleanup was attempted.}"
  fi
  pause
}

instance_action() {
  local action="$1" instance="$2" environment="$3" directory="$4" choice rc
  if [[ "$action" == 'Clean reinstall' ]]; then
    set +e
    run_installation_flow clean_reinstall_action "$instance" "$directory" "$environment"
    rc=$?
    set -e
    if (( rc == 130 )); then echo_info 'Clean reinstall interrupted. Existing state was preserved where possible.'; pause; fi
    return 0
  fi
  ui_screen "Manage / $instance / $action"
  case "$action" in
    'View logs') echo_note 'Log viewer is not implemented yet.'; pause; return 0 ;;
    'Configuration')
      printf '%-22s %s\n' 'Instance:' "$instance" 'Environment:' "$environment" \
        'Runtime directory:' "$directory" 'Database:' 'PostgreSQL 18.7 (internal)' \
        'Reverse proxy:' 'Nginx (host)' 'Configuration:' 'No secrets shown'
      pause; return 0 ;;
    'Health check') show_diagnostics; return 0 ;;
    'Backup & restore')
      menu_select choice back \
        'backup|Create backup (preview)' 'restore|Restore backup (preview)' 'back|Back' || return 0
      if [[ "$choice" != back ]]; then ui_preview_action; fi
      return 0 ;;
    'Uninstall')
      echo_info 'Future destructive operations will require explicit instance identification and confirmation.'
      ;;
  esac
  printf 'Selected operation: %s\nInstance: %s\n\n' "$action" "$instance"
  menu_select choice back 'confirm|Confirm (preview only)' 'back|Cancel' || return 0
  if [[ "$choice" == confirm ]]; then ui_preview_action; fi
}

manage_instance() {
  local instance="$1" environment="$2" directory="$3" choice
  while true; do
    ui_screen 'Manage FluidWeb' ''
    printf '%-18s %s\n' 'Instance:' "$instance" 'Environment:' "$environment" \
      'Status:' 'Development infrastructure increment; other lifecycle actions are previews'
    printf '\n'
    menu_select choice start \
      'start|Start' 'stop|Stop' 'restart|Restart' 'logs|View logs' \
      'config|Configuration' 'health|Health check' 'backup|Backup & restore' \
      'update|Update' 'reinstall|Clean reinstall' 'uninstall|Uninstall' 'back|Back' || return 0
    case "$choice" in
      start) instance_action 'Start' "$instance" "$environment" "$directory" ;;
      stop) instance_action 'Stop' "$instance" "$environment" "$directory" ;;
      restart) instance_action 'Restart' "$instance" "$environment" "$directory" ;;
      logs) instance_action 'View logs' "$instance" "$environment" "$directory" ;;
      config) instance_action 'Configuration' "$instance" "$environment" "$directory" ;;
      health) instance_action 'Health check' "$instance" "$environment" "$directory" ;;
      backup) instance_action 'Backup & restore' "$instance" "$environment" "$directory" ;;
      update) instance_action 'Update' "$instance" "$environment" "$directory" ;;
      reinstall) instance_action 'Clean reinstall' "$instance" "$environment" "$directory" ;;
      uninstall) instance_action 'Uninstall' "$instance" "$environment" "$directory" ;;
      back) return 0 ;;
    esac
  done
}

manage_installations() {
  local choice name mode directory report base=/opt/fluidweb
  local -a entries
  while true; do
    ui_screen 'Manage Installations' ''
    entries=()
    report="$(instance_discover "$base")"
    while IFS=$'\t' read -r name mode; do
      [[ -n "$name" ]] || continue
      entries+=("instance:$name|$name ($mode)")
    done <<< "$report"
    if (( ${#entries[@]} == 0 )); then
      printf '%s\n\n' 'No recognized instances in /opt/fluidweb.'
    fi
    entries+=('custom|Select another runtime directory' 'back|Back')
    menu_select choice back "${entries[@]}" || return 0
    case "$choice" in
      back) return 0 ;;
      custom)
        directory=''
        ui_field directory 'Runtime directory' '' || continue
        ;;
      instance:*) directory="$base/${choice#instance:}" ;;
      *) continue ;;
    esac
    if [[ ! "$directory" =~ ^/[a-zA-Z0-9._/-]+$ || ! -d "$directory" || -L "$directory" || ! -O "$directory" || "$(realpath -e -- "$directory" 2>/dev/null)" != "$directory" ]]; then
      echo_error 'Select a canonical runtime directory owned by the current user.'; pause; continue
    fi
    name="$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME)" || { echo_error 'Instance configuration not found.'; pause; continue; }
    mode="$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" || { echo_error 'Invalid instance environment.'; pause; continue; }
    if [[ ! "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ || "${directory##*/}" != "$name" || ( "$mode" != Development && "$mode" != Production ) ]]; then
      echo_error 'Invalid instance identity.'; pause; continue
    fi
    manage_instance "$name" "$mode" "$directory"
  done
}

# The panel toggle is a local UI action, not navigation.
main_menu_local_action() {
  [[ "$1" == session-toggle ]] || return 1
  ui_session_toggle
}

main() {
  local choice rc installation_notice=''
  local -a session_options=()
  if (( UI_ALTERNATE )); then session_options=('session-toggle|Session log'); fi
  while true; do
    ui_screen 'Installation & Administration' ''
    if [[ -n "$installation_notice" ]]; then
      echo_info "$installation_notice"
      printf '\n'
      installation_notice=''
    fi
    menu_select choice new --on-select main_menu_local_action \
      'new|New installation' 'manage|Manage installations' \
      'requirements|System requirements' 'diagnostics|Diagnostics' "${session_options[@]}" 'back|Exit' || return 0
    case "$choice" in
      new)
        # Capture child status without suppressing errexit inside the child.
        set +e
        run_installation_flow new_installation_flow
        rc=$?
        set -e
        case "$rc" in
          0) ;;
          130) installation_notice='Installation canceled.' ;;
          *) installation_notice="Installation interrupted (exit $rc)." ;;
        esac
        ;;
      manage) manage_installations ;;
      requirements) show_requirements ;;
      diagnostics) show_diagnostics ;;
      back) return 0 ;;
    esac
  done
}
main

#!/usr/bin/env bash
set -Eeuo pipefail

# Host inventory is read-only. Installation and lifecycle actions remain previews.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/log.sh"
source "$SCRIPT_DIR/lib/ui.sh"
source "$SCRIPT_DIR/lib/requirements.sh"

usage() {
  printf '%s\n' 'Usage: bash install.sh [--plain|--help]' \
    'Read-only system requirements; installation and lifecycle actions are previews.'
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

valid_domain() {
  local domain="$1" label
  local -a labels
  [[ "${#domain}" -le 253 && "$domain" == *.* && "$domain" != .* && "$domain" != *. && "$domain" != *..* ]] || return 1
  IFS=. read -r -a labels <<< "$domain"
  for label in "${labels[@]}"; do
    [[ "$label" =~ ^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?$ ]] || return 1
  done
  [[ ! "${labels[-1]}" =~ ^[0-9]+$ ]]
}

installation_preview() {
  local mode="$1" name="$2" domain="$3" port="$4" i url
  local -a stages=('System requirements' 'Docker Engine' 'Docker Compose' \
    'Instance configuration' 'Database' 'Backend' 'Frontend' \
    'Nginx virtual host' 'Platform health check')
  ui_screen "Installation / $mode"
  printf '%-22s %s\n' 'Instance:' "$name" 'Domain:' "$domain" \
    'Nginx upstream:' "127.0.0.1:$port"
  printf '\n'
  echo_info 'Installation preview - all stage results are simulated.'
  printf '\n'
  ui_progress_init "${stages[@]}"
  for i in "${!stages[@]}"; do
    ui_progress_update "$i" RUNNING
    # Short visual demonstration only; never delay noninteractive tests.
    if (( UI_ALTERNATE )) && command -v sleep >/dev/null 2>&1; then sleep 0.25; fi
    ui_progress_update "$i" OK
  done
  ui_progress_end
  printf '\n'
  echo_success 'Installation preview completed.'
  printf '%s\n' 'No commands were run and no changes were saved.'
  if [[ "$mode" == Development ]]; then
    url="http://$domain"
  else
    url="https://$domain"
  fi
  printf '\n%s\n\n' "Example application URL (not verified): $url"
  pause
}

new_installation() {
  local mode name directory port domain url default_port choice previous_name default_directory
  ui_screen 'New Installation / Environment'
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
  port="$default_port"
  while true; do
    ui_screen "New Installation / $mode / Configuration"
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
    ui_field port 'Local frontend upstream port' "$port" || return 0
    if [[ ! "$port" =~ ^[0-9]{1,5}$ ]] || (( 10#$port < 1 || 10#$port > 65535 )); then
      echo_error 'Enter a port between 1 and 65535.'
      port="$default_port"
      pause
      continue
    fi
    port=$((10#$port))
    if [[ "$mode" == Development ]]; then
      url="http://$domain"
    else
      url="https://$domain (TLS configuration pending)"
    fi
    ui_screen "New Installation / $mode / Review"
    printf '%-22s %s\n' 'Environment:' "$mode" 'Instance:' "$name" \
      'Runtime directory:' "$directory" 'Domain:' "$domain" \
      'Frontend upstream:' "127.0.0.1:$port" 'Application URL:' "$url" \
      'Reverse proxy:' 'Nginx (host)' 'Database:' 'PostgreSQL 18 (internal)' \
      'Core:' 'PHP / Symfony' 'Frontend:' 'Angular / NG-ZORRO'
    printf '\n%s\n\n' 'Configuration is not persisted in the preview.'
    menu_select choice install \
      'install|Install' 'edit|Edit configuration' 'back|Back' || return 0
    case "$choice" in
      back) return 0 ;;
      edit) continue ;;
      install) installation_preview "$mode" "$name" "$domain" "$port"; return 0 ;;
    esac
  done
}

show_requirements() {
  local choice report label status detail color
  while true; do
    ui_screen 'System Requirements' 'HOST INVENTORY | Read-only checks'
    report="$(requirements_collect)"
    while IFS=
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

instance_action() {
  local action="$1" instance="$2" choice
  ui_screen "Manage / $instance / $action"
  case "$action" in
    'View logs') echo_note 'No real logs are available in the preview.'; pause; return 0 ;;
    'Configuration')
      printf '%-22s %s\n' 'Instance:' "$instance" 'Environment:' "$3" \
        'Runtime directory:' "/opt/fluidweb/$instance" 'Database:' 'PostgreSQL 18 (internal)' \
        'Reverse proxy:' 'Nginx (host)' 'Configuration:' 'Sample only; no secrets shown'
      pause; return 0 ;;
    'Health check') show_diagnostics; return 0 ;;
    'Backup & restore')
      menu_select choice back \
        'backup|Create backup (preview)' 'restore|Restore backup (preview)' 'back|Back' || return 0
      if [[ "$choice" != back ]]; then ui_preview_action; fi
      return 0 ;;
    'Clean reinstall'|'Uninstall')
      echo_info 'Future destructive operations will require explicit instance identification and confirmation.'
      ;;
  esac
  printf 'Selected operation: %s\nInstance: %s (sample)\n\n' "$action" "$instance"
  menu_select choice back 'confirm|Confirm (preview only)' 'back|Cancel' || return 0
  if [[ "$choice" == confirm ]]; then ui_preview_action; fi
}

manage_instance() {
  local instance="$1" environment="$2" choice
  while true; do
    ui_screen 'Manage FluidWeb'
    printf '%-18s %s\n' 'Instance:' "$instance (sample)" 'Environment:' "$environment" \
      'Status:' 'Not checked - preview only'
    printf '\n'
    menu_select choice start \
      'start|Start' 'stop|Stop' 'restart|Restart' 'logs|View logs' \
      'config|Configuration' 'health|Health check' 'backup|Backup & restore' \
      'update|Update' 'reinstall|Clean reinstall' 'uninstall|Uninstall' 'back|Back' || return 0
    case "$choice" in
      start) instance_action 'Start' "$instance" "$environment" ;;
      stop) instance_action 'Stop' "$instance" "$environment" ;;
      restart) instance_action 'Restart' "$instance" "$environment" ;;
      logs) instance_action 'View logs' "$instance" "$environment" ;;
      config) instance_action 'Configuration' "$instance" "$environment" ;;
      health) instance_action 'Health check' "$instance" "$environment" ;;
      backup) instance_action 'Backup & restore' "$instance" "$environment" ;;
      update) instance_action 'Update' "$instance" "$environment" ;;
      reinstall) instance_action 'Clean reinstall' "$instance" "$environment" ;;
      uninstall) instance_action 'Uninstall' "$instance" "$environment" ;;
      back) return 0 ;;
    esac
  done
}

manage_installations() {
  local choice
  while true; do
    ui_screen 'Manage Installations'
    printf '%s\n\n' 'Example instances for testing navigation. No real instances were discovered.'
    menu_select choice development 'development|fluidweb-dev (Development - sample)' \
      'production|fluidweb-prod (Production - sample)' 'back|Back' || return 0
    case "$choice" in
      development) manage_instance fluidweb-dev Development ;;
      production) manage_instance fluidweb-prod Production ;;
      back) return 0 ;;
    esac
  done
}

main() {
  local choice
  while true; do
    ui_screen 'Installation & Administration'
    menu_select choice new \
      'new|New installation' 'manage|Manage installations' \
      'requirements|System requirements' 'diagnostics|Diagnostics' 'back|Exit' || return 0
    case "$choice" in
      new) new_installation ;;
      manage) manage_installations ;;
      requirements) show_requirements ;;
      diagnostics) show_diagnostics ;;
      back) return 0 ;;
    esac
  done
}
main
\t' read -r label status detail; do
      case "$status" in
        OK|FOUND) color="$GREEN" ;;
        MISSING|UNKNOWN|PENDING) color="$YELLOW" ;;
        UNSUPPORTED) color="$RED" ;;
        *) color="$NC" ;;
      esac
      printf '%-23s %b%-13s%b %s\n' "$label" "$color" "[$status]" "$NC" "$detail"
    done <<< "$report"
    printf '\n%s\n' 'Inventory only. Installation readiness and supported versions are not certified.'
    printf '%s\n\n' 'No packages were installed, no sudo requested, and no system configuration changed.'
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

instance_action() {
  local action="$1" instance="$2" choice
  ui_screen "Manage / $instance / $action"
  case "$action" in
    'View logs') echo_note 'No real logs are available in the preview.'; pause; return 0 ;;
    'Configuration')
      printf '%-22s %s\n' 'Instance:' "$instance" 'Environment:' "$3" \
        'Runtime directory:' "/opt/fluidweb/$instance" 'Database:' 'PostgreSQL 18 (internal)' \
        'Reverse proxy:' 'Nginx (host)' 'Configuration:' 'Sample only; no secrets shown'
      pause; return 0 ;;
    'Health check') show_diagnostics; return 0 ;;
    'Backup & restore')
      menu_select choice back \
        'backup|Create backup (preview)' 'restore|Restore backup (preview)' 'back|Back' || return 0
      if [[ "$choice" != back ]]; then ui_preview_action; fi
      return 0 ;;
    'Clean reinstall'|'Uninstall')
      echo_info 'Future destructive operations will require explicit instance identification and confirmation.'
      ;;
  esac
  printf 'Selected operation: %s\nInstance: %s (sample)\n\n' "$action" "$instance"
  menu_select choice back 'confirm|Confirm (preview only)' 'back|Cancel' || return 0
  if [[ "$choice" == confirm ]]; then ui_preview_action; fi
}

manage_instance() {
  local instance="$1" environment="$2" choice
  while true; do
    ui_screen 'Manage FluidWeb'
    printf '%-18s %s\n' 'Instance:' "$instance (sample)" 'Environment:' "$environment" \
      'Status:' 'Not checked - preview only'
    printf '\n'
    menu_select choice start \
      'start|Start' 'stop|Stop' 'restart|Restart' 'logs|View logs' \
      'config|Configuration' 'health|Health check' 'backup|Backup & restore' \
      'update|Update' 'reinstall|Clean reinstall' 'uninstall|Uninstall' 'back|Back' || return 0
    case "$choice" in
      start) instance_action 'Start' "$instance" "$environment" ;;
      stop) instance_action 'Stop' "$instance" "$environment" ;;
      restart) instance_action 'Restart' "$instance" "$environment" ;;
      logs) instance_action 'View logs' "$instance" "$environment" ;;
      config) instance_action 'Configuration' "$instance" "$environment" ;;
      health) instance_action 'Health check' "$instance" "$environment" ;;
      backup) instance_action 'Backup & restore' "$instance" "$environment" ;;
      update) instance_action 'Update' "$instance" "$environment" ;;
      reinstall) instance_action 'Clean reinstall' "$instance" "$environment" ;;
      uninstall) instance_action 'Uninstall' "$instance" "$environment" ;;
      back) return 0 ;;
    esac
  done
}

manage_installations() {
  local choice
  while true; do
    ui_screen 'Manage Installations'
    printf '%s\n\n' 'Example instances for testing navigation. No real instances were discovered.'
    menu_select choice development 'development|fluidweb-dev (Development - sample)' \
      'production|fluidweb-prod (Production - sample)' 'back|Back' || return 0
    case "$choice" in
      development) manage_instance fluidweb-dev Development ;;
      production) manage_instance fluidweb-prod Production ;;
      back) return 0 ;;
    esac
  done
}

main() {
  local choice
  while true; do
    ui_screen 'Installation & Administration'
    menu_select choice new \
      'new|New installation' 'manage|Manage installations' \
      'requirements|System requirements' 'diagnostics|Diagnostics' 'back|Exit' || return 0
    case "$choice" in
      new) new_installation ;;
      manage) manage_installations ;;
      requirements) show_requirements ;;
      diagnostics) show_diagnostics ;;
      back) return 0 ;;
    esac
  done
}
main

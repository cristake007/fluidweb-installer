#!/usr/bin/env bash
set -Eeuo pipefail

# Interface prototype: deliberately no Docker, sudo, package or filesystem actions.
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/lib/log.sh"
source "$SCRIPT_DIR/lib/ui.sh"
source "$SCRIPT_DIR/lib/platform_ui.sh"

usage() {
  printf '%s\n' 'Usage: bash install.sh [--plain|--help]' \
    'Interactive UI preview. All installation data is illustrative.'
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
  local mode="$1" name="$2" domain="$3" port="$4"
  ui_screen "INSTALLATION / $mode"
  printf '%-22s %s\n' 'Instance:' "$name" 'Domain:' "$domain" \
    'Nginx upstream:' "127.0.0.1:$port"
  printf '\n%s\n\n' 'Installation selected. Preview of the installation stages:'
  printf '  - %s\n' 'Check host requirements' 'Prepare instance configuration' \
    'Prepare Docker services' 'Configure host Nginx virtual host' \
    'Verify platform availability'
  printf '\n'
  ui_preview_action
}

new_installation() {
  local mode name directory port domain url default_port choice previous_name default_directory
  ui_screen 'NEW INSTALLATION / Environment'
  printf '%s\n\n' 'Select the environment to configure.'
  menu_select mode 'Enter your choice' '' \
    '1|Development - editable sources, automatic reload' \
    '2|Production - versioned release' '0|Back' || return 0
  case "$mode" in
    0) return 0 ;;
    1) mode=Development; name=fluidweb-dev; default_port=8080; domain=fluidweb.localhost ;;
    2) mode=Production; name=fluidweb-prod; default_port=8081; domain='' ;;
  esac
  directory="/opt/fluidweb/$name"
  port="$default_port"
  while true; do
    ui_screen "NEW INSTALLATION / $mode / Configuration"
    printf '%s\n\n' 'Press Enter to accept a default; enter 0 in any field to go back.'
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
    ui_screen "NEW INSTALLATION / $mode / Review"
    printf '%-22s %s\n' 'Environment:' "$mode" 'Instance:' "$name" \
      'Runtime directory:' "$directory" 'Domain:' "$domain" \
      'Frontend upstream:' "127.0.0.1:$port" 'Application URL:' "$url" \
      'Reverse proxy:' 'Nginx (host)' 'Database:' 'PostgreSQL 18 (internal)' \
      'Core:' 'PHP / Symfony' 'Frontend:' 'Angular / NG-ZORRO'
    printf '\n%s\n\n' 'Configuration is not persisted in the preview.'
    menu_select choice 'Enter your choice' '' \
      '1|Install' '2|Edit configuration' '0|Back' || return 0
    case "$choice" in
      0) return 0 ;;
      2) continue ;;
      1) installation_preview "$mode" "$name" "$domain" "$port"; return 0 ;;
    esac
  done
}

show_requirements() {
  ui_screen 'SYSTEM REQUIREMENTS'
  printf '%-27s %s\n' 'Linux / CPU architecture' 'Not checked' \
    'Docker Engine' 'Not checked' 'Docker Compose v2' 'Not checked' 'Nginx (host)' 'Not checked' \
    'Memory / disk space' 'Not checked' 'Network / ports' 'Not checked' \
    'Permissions' 'Not checked'
  printf '\n%s\n\n' 'No host inspection has been performed.'
  local choice
  menu_select choice 'Enter your choice' '0' '1|Preview preflight check' '0|Back' || return 0
  if [[ "$choice" == 1 ]]; then ui_preview_action; fi
}

show_diagnostics() {
  ui_screen 'DIAGNOSTICS'
  printf '%-25s %s\n' 'Docker connectivity' 'Not checked' \
    'Instance discovery' 'Not checked' 'Host Nginx / vhost' 'Not checked' 'Frontend / API health' 'Not checked' \
    'Database readiness' 'Not checked' 'Installer logs' 'Not available in preview'
  printf '\n'
  local choice
  menu_select choice 'Enter your choice' '0' '1|Preview diagnostic run' '0|Back' || return 0
  if [[ "$choice" == 1 ]]; then ui_preview_action; fi
}

instance_action() {
  local action="$1" instance="$2" choice
  ui_screen "MANAGE / $instance / $action"
  case "$action" in
    'View logs') echo_note 'No real logs are available in the preview.'; pause; return 0 ;;
    'Configuration')
      printf '%-22s %s\n' 'Instance:' "$instance" 'Environment:' "$3" \
        'Runtime directory:' "/opt/fluidweb/$instance" 'Database:' 'PostgreSQL 18 (internal)' \
        'Reverse proxy:' 'Nginx (host)' 'Configuration:' 'Sample only; no secrets shown'
      pause; return 0 ;;
    'Health check') show_diagnostics; return 0 ;;
    'Backup & restore')
      menu_select choice 'Enter your choice' '0' \
        '1|Create backup (preview)' '2|Restore backup (preview)' '0|Back' || return 0
      if [[ "$choice" != 0 ]]; then ui_preview_action; fi
      return 0 ;;
    'Clean reinstall'|'Uninstall')
      echo_info 'Future destructive operations will require explicit instance identification and confirmation.'
      ;;
  esac
  printf 'Selected operation: %s\nInstance: %s (sample)\n\n' "$action" "$instance"
  menu_select choice 'Enter your choice' '0' '1|Confirm (preview only)' '0|Cancel' || return 0
  if [[ "$choice" == 1 ]]; then ui_preview_action; fi
}

manage_instance() {
  local instance="$1" environment="$2" choice
  local -a actions=('Start' 'Stop' 'Restart' 'View logs' 'Configuration' 'Health check' \
    'Backup & restore' 'Update' 'Clean reinstall' 'Uninstall')
  local -a entries=()
  local i
  for i in "${!actions[@]}"; do entries+=("$((i+1))|${actions[i]}"); done
  entries+=('0|Back')
  while true; do
    ui_screen 'MANAGE FLUIDWEB'
    printf '%-18s %s\n' 'Instance:' "$instance (sample)" 'Environment:' "$environment" \
      'Status:' 'Not checked - preview only'
    printf '\n'
    menu_select choice 'Enter your choice' '' "${entries[@]}" || return 0
    [[ "$choice" == 0 ]] && return 0
    instance_action "${actions[choice-1]}" "$instance" "$environment"
  done
}

manage_installations() {
  local choice
  while true; do
    ui_screen 'MANAGE INSTALLATIONS'
    printf '%s\n\n' 'Example instances for testing navigation. No real instances were discovered.'
    menu_select choice 'Enter your choice' '' '1|fluidweb-dev (Development - sample)' \
      '2|fluidweb-prod (Production - sample)' '0|Back' || return 0
    case "$choice" in
      1) manage_instance fluidweb-dev Development ;;
      2) manage_instance fluidweb-prod Production ;;
      0) return 0 ;;
    esac
  done
}

main() {
  local choice
  while true; do
    ui_screen 'MAIN MENU'
    menu_select choice 'Enter your choice' '' \
      '1|New installation' '2|Manage installations' \
      '3|System requirements' '4|Diagnostics' '0|Exit' || return 0
    case "$choice" in
      1) new_installation ;;
      2) manage_installations ;;
      3) show_requirements ;;
      4) show_diagnostics ;;
      0) return 0 ;;
    esac
  done
}
main

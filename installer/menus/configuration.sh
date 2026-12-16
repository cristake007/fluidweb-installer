#!/usr/bin/env bash
# New installation environment, configuration form and review.
# Sourced by admin_menu.sh; do not execute directly.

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
    ui_field domain 'Domain or VPS IPv4 (Development)' "$domain" || return 0
    if ! valid_instance_host "$mode" "$domain"; then
      echo_error 'Enter a domain or (Development only) an IPv4 address, without scheme, path or port.'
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
      'Backend:' 'Java / Open Liberty' 'Frontend:' 'Angular CLI (default welcome page)'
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

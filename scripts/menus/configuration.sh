#!/usr/bin/env bash
# New installation environment, configuration form and review.
# Sourced by admin_menu.sh; do not execute directly.

new_installation_flow() {
  local mode name directory port domain url default_port choice error access_mode
  ui_screen 'New Installation / Environment' ''
  printf '%s\n\n' 'Select the environment to configure.'
  menu_select mode development \
    'development|Development - editable sources, automatic reload' \
    'production|Production - versioned release' 'back|Back' || return 0
  case "$mode" in
    back) return 0 ;;
    development) mode=Development; default_port=8080; domain='' ;;
    production) mode=Production; default_port=8081; domain='' ;;
  esac
  directory="$(instance_slot_path "$mode")" || { echo_error 'Runtime slot registry is unavailable.'; pause; return 0; }
  name="${directory##*/}"
  if ! error="$(instance_check_runtime_target "$directory" 2>&1)"; then
    echo_error "$mode installation slot is already occupied or unavailable."
    printf '%s\n' "$error" 'Use Manage installations for an existing installation.'
    if [[ "$mode" == Development ]]; then
      echo_info 'If the instance metadata is missing, use Inspect / recover orphan Development.'
    fi
    pause; return 0
  fi
  access_mode=local
  local previous_name
  port=''
  while true; do
    ui_screen "New Installation / $mode / Configuration" ''
    printf '%s\n\n' 'Press Enter to accept a default; type :back in any field to go back.'
    previous_name="$name"
    ui_field name 'Instance name' "$name" || return 0
    if ! instance_name_valid "$mode" "$name"; then
      echo_error 'Invalid instance name.'; name="$previous_name"; pause; continue
    fi
    if [[ "$directory" == */"$previous_name" ]]; then directory="${directory%/*}/$name"; fi
    ui_field directory 'Runtime directory' "$directory" || return 0
    if ! error="$(instance_slot_candidate "$mode" "$name" "$directory" 2>&1)"; then
      echo_error "$error"; pause; continue
    fi
    if [[ "$mode" == Development ]]; then
      menu_select access_mode "$access_mode" \
        'local|Localhost (local access only)' \
        'public|Public IP (automatic detection)' 'back|Back' || return 0
      case "$access_mode" in
        back) return 0 ;;
        local) domain=127.0.0.1 ;;
        public)
          echo_info 'Detecting public IPv4 address...'
          if ! domain="$(instance_public_ipv4 2>&1)"; then
            echo_error 'Public IPv4 detection failed. Check outbound HTTPS and curl/wget availability.'
            if [[ -n "$domain" ]]; then printf '%s\n' "$domain"; fi
            pause; continue
          fi
          echo_info "Detected public IPv4: $domain"
          ;;
      esac
    else
      access_mode=domain
      ui_field domain 'Production domain' "$domain" || return 0
      if ! valid_domain "$domain"; then
        echo_error 'Enter a domain without scheme, path or port.'
        domain=''
        pause; continue
      fi
      domain="${domain,,}"
    fi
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
      url="http://$domain"
    fi
    ui_screen "New Installation / $mode / Review" ''
    printf '%-22s %s\n' 'Environment:' "$mode" 'Instance:' "$name" \
      'Runtime directory:' "$directory" 'Access mode:' "$access_mode" 'Address:' "$domain" \
      'Frontend upstream:' "127.0.0.1:$port" 'Application URL:' "$url" \
      'Reverse proxy:' "$([[ "$mode" == Production ]] && printf '%s' 'Nginx (host, HTTP)' || printf '%s' 'Nginx (host)')" \
      'Database:' 'PostgreSQL 18.7 (internal)' \
      'Backend:' 'Java / Open Liberty' 'Frontend:' "$([[ "$mode" == Production ]] && printf '%s' 'Angular alpha shell in release image' || printf '%s' 'Angular CLI (default welcome page)')"
    if [[ "$mode" == Production ]]; then
      echo_info 'Public HTTP is configured here. Configure HTTPS on an external reverse proxy.'
    fi
    if [[ "$access_mode" == public ]]; then
      echo_info 'Public Development HTTP: allow port 80 in the firewall only for intended testers.'
    fi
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

#!/usr/bin/env bash
# Manage only existing, verified containers. No Compose build/up/down or host changes.

lifecycle_verified_ids() {
  local name="$1" directory="$2" environment="$3"
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ && "${directory##*/}" == "$name" ]] || return 1
  [[ "$environment" == Development || "$environment" == Production ]] || return 1
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" && "$(realpath -e -- "$directory")" == "$directory" ]] || return 1
  [[ "$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME)" == "$name" &&
     "$(instance_conf_value "$directory/instance.conf" COMPOSE_PROJECT_NAME)" == "$name" &&
     "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" == "$environment" ]] || return 1
  if [[ "$environment" == Production ]]; then
    reinstall_check_runtime "$name" "$directory" "$SCRIPT_DIR/.." Production || return 1
  fi
  reinstall_check_resources "$name" "$directory" ids
}

lifecycle_container_state() {
  docker_install_command "$DOCKER_ACCESS" container inspect --format '{{.State.Status}}|{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$1"
}

lifecycle_service_status() {
  local id="$1" state
  if [[ -z "$id" ]]; then printf '%s' 'Not provisioned'; return 0; fi
  state="$(lifecycle_container_state "$id" 2>/dev/null)" || { printf '%s' Unknown; return 0; }
  case "$state" in
    running\|healthy) printf '%s' Healthy ;;
    running\|starting) printf '%s' Starting ;;
    running\|unhealthy) printf '%s' Unhealthy ;;
    running\|none) printf '%s' 'Running (unchecked)' ;;
    exited\|*|created\|*) printf '%s' Stopped ;;
    restarting\|*) printf '%s' Restarting ;;
    paused\|*) printf '%s' Paused ;;
    dead\|*) printf '%s' Failed ;;
    *) printf '%s' Unknown ;;
  esac
}

lifecycle_status() (
  local name="$1" directory="$2" environment="$3" ids db backend frontend rc=0
  DOCKER_ACCESS=direct
  docker_access_probe direct || rc=$?
  if (( rc != 0 )); then
    if (( rc == 2 )) && type -P sudo >/dev/null 2>&1 && docker_access_probe sudo; then
      DOCKER_ACCESS=sudo
    else
      printf '%s\n' 'Unknown (Docker access unavailable)'
      return 0
    fi
  fi
  if ! ids="$(lifecycle_verified_ids "$name" "$directory" "$environment" 2>/dev/null)"; then
    printf '%s\n' 'Unknown (instance resources could not be verified)'
    return 0
  fi
  if [[ "$ids" == absent ]]; then printf '%s\n' 'Not provisioned'; return 0; fi
  IFS='|' read -r db backend frontend <<< "$ids"
  if [[ "$environment" == Production ]]; then
    printf 'Database: %s | Application: %s\n' "$(lifecycle_service_status "$db")" "$(lifecycle_service_status "$backend")"
  else
    printf 'Database: %s | Backend: %s | Frontend: %s\n' "$(lifecycle_service_status "$db")" "$(lifecycle_service_status "$backend")" "$(lifecycle_service_status "$frontend")"
  fi
)

lifecycle_start_service() {
  local id="$1" label="$2" wait_seconds="$3" state deadline
  state="$(lifecycle_container_state "$id")" || return 1
  case "$state" in
    running\|*|restarting\|*) ;;
    created\|*|exited\|*)
      docker_install_command "$DOCKER_ACCESS" container start "$id" >/dev/null || return 1 ;;
    *) printf '%s cannot be started from its current state.\n' "$label" >&2; return 1 ;;
  esac
  deadline=$((SECONDS + wait_seconds))
  while (( SECONDS < deadline )); do
    state="$(lifecycle_container_state "$id")" || return 1
    case "$state" in
      running\|healthy) return 0 ;;
      running\|starting|running\|unhealthy|restarting\|*) sleep 2 ;;
      *) printf '%s did not become healthy (%s).\n' "$label" "$state" >&2; return 1 ;;
    esac
  done
  printf '%s did not become healthy within %s seconds. Existing resources were preserved.\n' "$label" "$wait_seconds" >&2
  return 1
}

lifecycle_stop_service() {
  local id="$1" label="$2" state
  state="$(lifecycle_container_state "$id")" || return 1
  case "$state" in
    exited\|*|created\|*) return 0 ;;
    running\|*|restarting\|*)
      docker_install_command "$DOCKER_ACCESS" container stop --time 30 "$id" >/dev/null || return 1 ;;
    *) printf '%s cannot be stopped from its current state.\n' "$label" >&2; return 1 ;;
  esac
  state="$(lifecycle_container_state "$id")" || return 1
  case "$state" in exited\|*|created\|*) return 0 ;; esac
  printf '%s is not stopped (%s).\n' "$label" "$state" >&2
  return 1
}

lifecycle_change() {
  local action="$1" name="$2" directory="$3" environment="$4" callback="${5:-}"
  local ids db backend frontend completed=0 total=1 app_label=Backend
  case "$action" in Start|Stop|Restart) ;; *) return 2 ;; esac
  ids="$(lifecycle_verified_ids "$name" "$directory" "$environment")" || {
    printf '%s\n' 'Instance resource ownership could not be verified. No changes were made.' >&2; return 1
  }
  [[ "$ids" != absent ]] || { printf '%s\n' 'No existing containers. Install the infrastructure first.' >&2; return 1; }
  IFS='|' read -r db backend frontend <<< "$ids"
  [[ "$environment" != Production ]] || app_label=Application
  [[ -z "$backend" ]] || total=$((total + 1))
  [[ -z "$frontend" ]] || total=$((total + 1))
  [[ "$action" != Restart ]] || total=$((total * 2))
  if [[ "$action" == Stop || "$action" == Restart ]]; then
    if [[ -n "$frontend" ]]; then
      lifecycle_stop_service "$frontend" Frontend || return 1
      completed=$((completed + 1)); operation_progress "$callback" "$completed" "$total"
    fi
    if [[ -n "$backend" ]]; then
      lifecycle_stop_service "$backend" "$app_label" || return 1
      completed=$((completed + 1)); operation_progress "$callback" "$completed" "$total"
    fi
    lifecycle_stop_service "$db" Database || return 1
    completed=$((completed + 1)); operation_progress "$callback" "$completed" "$total"
  fi
  if [[ "$action" == Start || "$action" == Restart ]]; then
    lifecycle_start_service "$db" Database 180 || return 1
    completed=$((completed + 1)); operation_progress "$callback" "$completed" "$total"
    if [[ -n "$backend" ]]; then
      lifecycle_start_service "$backend" "$app_label" 600 || return 1
      completed=$((completed + 1)); operation_progress "$callback" "$completed" "$total"
    fi
    if [[ -n "$frontend" ]]; then
      lifecycle_start_service "$frontend" Frontend 300 || return 1
      completed=$((completed + 1)); operation_progress "$callback" "$completed" "$total"
    fi
  fi
  if [[ -z "$backend" ]]; then printf '%s is not provisioned.\n' "$app_label"; fi
  if [[ -z "$frontend" && "$environment" == Development ]]; then printf '%s\n' 'Frontend is not provisioned.'; fi
}

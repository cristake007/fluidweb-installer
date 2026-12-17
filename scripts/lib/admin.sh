#!/usr/bin/env bash
# The application owns account rules (BOOT-018/019); the installer only runs
# fluidweb-admin in the verified application container of the instance.

# Return: 0 done (password on stdout), 1 error, 3 account exists, 4 account
# missing, 5 command missing in this image, 6 application not running.
# stdout carries only the password. Container diagnostics go to the instance
# log and never into a variable that is shown or merged with the password.
admin_account() (
  set +x
  local command="$1" name="$2" directory="$3" environment="$4" ids db app frontend log state output rc=0
  case "$command" in create|reset-password) ;; *) return 1 ;; esac
  case "$environment" in
    Development) log="$directory/backend.log" ;;
    Production) log="$directory/production.log" ;;
    *) return 1 ;;
  esac
  [[ -f "$log" && ! -L "$log" && -O "$log" ]] || return 1
  ids="$(lifecycle_verified_ids "$name" "$directory" "$environment" 2>/dev/null)" || return 1
  [[ "$ids" != absent ]] || return 6
  IFS='|' read -r db app frontend <<< "$ids"
  [[ -n "$app" ]] || return 6
  state="$(lifecycle_container_state "$app" 2>/dev/null)" || return 1
  [[ "$state" == 'running|healthy' ]] || return 6
  printf '%s fluidweb-admin %s\n' "$(date -u +%FT%TZ)" "$command" >> "$log" || return 1
  output="$(docker_install_command "$DOCKER_ACCESS" exec "$app" fluidweb-admin "$command" </dev/null 2>> "$log")" || rc=$?
  case "$rc" in
    0) ;;
    3|4) return "$rc" ;;
    # Docker reports a missing or non-executable command as 127/126.
    126|127) return 5 ;;
    *) return 1 ;;
  esac
  # Exactly one nonempty line without whitespace; otherwise show nothing.
  [[ -n "$output" && "$output" != *[[:space:]]* ]] || return 1
  printf '%s\n' "$output"
)

admin_account_log() {
  case "$2" in
    Development) printf '%s\n' "$1/backend.log" ;;
    *) printf '%s\n' "$1/production.log" ;;
  esac
}

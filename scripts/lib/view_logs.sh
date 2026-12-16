#!/usr/bin/env bash
# Read-only access to instance installation files and verified container logs.

logs_instance_valid() {
  local name="$1" directory="$2" environment="$3"
  instance_slot_validate "$environment" "$name" "$directory" || return 1
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" &&
     "$(realpath -e -- "$directory")" == "$directory" &&
     "$(instance_conf_value "$directory/instance.conf" INSTANCE_NAME)" == "$name" &&
     "$(instance_conf_value "$directory/instance.conf" COMPOSE_PROJECT_NAME)" == "$name" &&
     "$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" == "$environment" ]]
}

logs_installation_file() {
  local directory="$1" service="$2" file
  case "$service" in database|backend|frontend|nginx|production) ;; *) return 1 ;; esac
  file="$directory/$service.log"
  [[ -f "$file" && ! -L "$file" && -O "$file" && -r "$file" ]] || return 1
  printf '%s\n' "$file"
}

logs_container_id() {
  local name="$1" directory="$2" environment="$3" service="$4" ids db backend frontend id
  ids="$(lifecycle_verified_ids "$name" "$directory" "$environment")" || return 1
  [[ "$ids" != absent ]] || return 1
  IFS='|' read -r db backend frontend <<< "$ids"
  case "$service" in
    database) id="$db" ;;
    backend|production) id="$backend" ;;
    frontend) id="$frontend" ;;
    *) return 1 ;;
  esac
  [[ "$id" =~ ^[0-9a-f]{64}$ ]] || return 1
  printf '%s\n' "$id"
}

# Strip ASCII terminal control characters; preserve text, tabs and line breaks.
# Logs are never executed or interpreted as ANSI format strings.
logs_plain_text() {
  LC_ALL=C tr -d '\000-\010\013-\037\177'
}

logs_stream() {
  local name="$1" directory="$2" environment="$3" kind="$4" service="$5" view="$6" file id
  local -a options=(--tail 100 --timestamps)
  logs_instance_valid "$name" "$directory" "$environment" || {
    echo 'Instance configuration could not be verified.' >&2; return 1;
  }
  case "$kind:$view" in
    installation:recent)
      file="$(logs_installation_file "$directory" "$service")" || {
        echo 'Installation log is missing or cannot be verified.' >&2; return 1;
      }
      tail -n 100 -- "$file" 2>&1 | logs_plain_text
      ;;
    container:recent|container:live)
      id="$(logs_container_id "$name" "$directory" "$environment" "$service")" || {
        echo 'Container is not provisioned or could not be verified.' >&2; return 1;
      }
      [[ "$view" != live ]] || options+=(--follow)
      docker_install_command "$DOCKER_ACCESS" container logs "${options[@]}" "$id" 2>&1 | logs_plain_text
      ;;
    *) return 2 ;;
  esac
}

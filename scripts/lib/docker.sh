#!/usr/bin/env bash
# The official topology uses the local system daemon, never an ambient remote context.
DOCKER_ACCESS=direct

# Read-only probes must never prompt for credentials. Bound them if timeout exists.
docker_probe_command() (
  local access="$1"
  shift
  local -a runner=() cmd=(docker --host unix:///var/run/docker.sock "$@")
  unset DOCKER_CONTEXT DOCKER_HOST
  export LC_ALL=C
  if type -P timeout >/dev/null 2>&1; then runner=(timeout 5); fi
  case "$access" in
    direct) ;;
    sudo) cmd=(sudo -n -- "${cmd[@]}") ;;
    *) return 1 ;;
  esac
  "${runner[@]}" "${cmd[@]}"
)

# Return: 0 accessible, 1 unavailable, 2 permission denied, 3 CLI missing.
docker_access_probe() {
  local access="$1" output
  type -P docker >/dev/null 2>&1 || return 3
  if output="$(docker_probe_command "$access" version --format '{{.Server.Version}}' 2>&1)" && [[ -n "$output" ]]; then
    return 0
  fi
  if [[ "$access" == direct && ( "$output" == *'permission denied'* || "$output" == *'Permission denied'* ) ]]; then
    return 2
  fi
  if [[ "$access" == direct && -S /var/run/docker.sock && ! -w /var/run/docker.sock ]]; then
    return 2
  fi
  return 1
}

docker_compose_probe() {
  local output
  output="$(docker_probe_command "$1" compose version --short 2>/dev/null)" && [[ -n "$output" ]]
}

# Installation commands use the same explicitly selected local daemon and
# privilege mode. No password prompt or remote context during progress.
docker_install_command() (
  local access="$1"
  shift
  unset DOCKER_CONTEXT DOCKER_HOST
  case "$access" in
    direct) docker --host unix:///var/run/docker.sock "$@" ;;
    sudo) sudo -n -- docker --host unix:///var/run/docker.sock "$@" ;;
    *) return 2 ;;
  esac
)

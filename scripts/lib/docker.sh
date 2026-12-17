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

# Classify Docker access without prompting. Prints the usable mode.
# Return: 0 usable, 3 Docker missing, 4 Docker not running or not responding,
# 5 sudo approval required, 6 no Docker access and no sudo.
docker_access_detect() {
  local rc=0
  docker_access_probe direct || rc=$?
  case "$rc" in
    0) printf '%s\n' direct; return 0 ;;
    2) ;;
    3) return 3 ;;
    *) return 4 ;;
  esac
  type -P sudo >/dev/null 2>&1 || return 6
  if docker_access_probe sudo; then printf '%s\n' sudo; return 0; fi
  # sudo -n fails before reaching Docker when no approval is cached.
  if sudo -n true >/dev/null 2>&1; then return 4; fi
  return 5
}

# Text for docker_access_detect codes; "short" is the Manage status form.
docker_access_message() {
  case "$1:${2:-}" in
    3:short) printf '%s\n' 'Docker is not installed' ;;
    4:short) printf '%s\n' 'Docker is not running' ;;
    5:short) printf '%s\n' 'sudo approval required for Docker' ;;
    6:short) printf '%s\n' 'no Docker access for this user' ;;
    3:*) printf '%s\n' 'Docker is not installed.' ;;
    4:*) printf '%s\n' 'Docker is not running or not responding. Start the Docker service, then try again.' ;;
    5:*) printf '%s\n' 'Docker on this server requires sudo approval.' ;;
    6:*) printf '%s\n' 'This user has no Docker access and sudo is not available.' ;;
    *:short) printf '%s\n' 'Docker access unavailable' ;;
    *) printf '%s\n' 'Docker access is unavailable.' ;;
  esac
}

# Keep an approved sudo session valid during long Docker operations, so
# sudo -n never fails midway. Never prompts: it only refreshes an existing
# approval. The loop ends when stopped, when its owner shell ends (checked
# every second), or when sudo no longer accepts the refresh.
sudo_keepalive_start() {
  (( EUID != 0 )) || return 0
  if [[ -n "${SUDO_KEEPALIVE_PID:-}" ]] && kill -0 "$SUDO_KEEPALIVE_PID" 2>/dev/null; then return 0; fi
  type -P sudo >/dev/null 2>&1 && sudo -n true >/dev/null 2>&1 || return 1
  local owner="$BASHPID" interval="${SUDO_KEEPALIVE_INTERVAL:-60}"
  (
    nap=''
    trap '[[ -z "$nap" ]] || kill "$nap" 2>/dev/null; exit 0' TERM
    while true; do
      for (( i = 0; i < interval; i++ )); do
        kill -0 "$owner" 2>/dev/null || exit 0
        sleep 1 & nap=$!
        wait "$nap" || :
        nap=''
      done
      sudo -n -v || exit 0
    done
  ) </dev/null >/dev/null 2>&1 &
  SUDO_KEEPALIVE_PID=$!
  SUDO_KEEPALIVE_OWNER="$BASHPID"
}

# Only the shell that started the loop stops it; subshells inherit the PID.
sudo_keepalive_stop() {
  [[ -n "${SUDO_KEEPALIVE_PID:-}" && "${SUDO_KEEPALIVE_OWNER:-}" == "$BASHPID" ]] || return 0
  kill "$SUDO_KEEPALIVE_PID" 2>/dev/null || :
  wait "$SUDO_KEEPALIVE_PID" 2>/dev/null || :
  SUDO_KEEPALIVE_PID=''
  SUDO_KEEPALIVE_OWNER=''
}

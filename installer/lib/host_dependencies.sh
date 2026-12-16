#!/usr/bin/env bash
# Host package provisioning. Inventory and user interaction are separate.
host_dependencies_nginx() {
  local binary
  binary="$(type -P nginx || true)"
  if [[ -z "$binary" && -x /usr/sbin/nginx ]]; then binary=/usr/sbin/nginx; fi
  [[ -n "$binary" ]] || return 1
  printf '%s\n' "$binary"
}

host_dependencies_os() {
  local key value distro='' version=''
  [[ -r /etc/os-release ]] || return 1
  while IFS='=' read -r key value; do
    value="${value#\"}"; value="${value%\"}"
    case "$key" in
      ID) distro="$value" ;;
      VERSION_ID) version="$value" ;;
    esac
  done < /etc/os-release
  case "$distro:$version" in
    debian:13) printf '%s\n' debian ;;
    ubuntu:24.04|ubuntu:26.04) printf '%s\n' ubuntu ;;
    *) return 1 ;;
  esac
}

host_dependencies_package_installed() {
  [[ "$(dpkg-query -W -f='${db:Status-Status}' "$1" 2>/dev/null)" == installed ]]
}

host_dependencies_buildx() {
  local output
  output="$(docker_probe_command "$1" buildx version 2>/dev/null)" && [[ -n "$output" ]]
}

# Prints package names, one per line. This operation is read-only.
host_dependencies_plan() {
  local mode="$1" distro='' engine=0 compose=0 buildx=0 nginx=0 rc=0 p
  local -a packages=()
  [[ "$mode" == Development || "$mode" == Production ]] || return 1
  if ! type -P docker >/dev/null 2>&1; then
    engine=1; compose=1
    [[ "$mode" != Development ]] || buildx=1
  else
    docker_compose_probe direct || compose=1
    if [[ "$mode" == Development ]]; then host_dependencies_buildx direct || buildx=1; fi
  fi
  if ! host_dependencies_nginx >/dev/null; then nginx=1; fi
  if (( engine == 0 && compose == 0 && buildx == 0 && nginx == 0 )); then return 0; fi
  if ! distro="$(host_dependencies_os)" || ! type -P apt-get >/dev/null || ! type -P dpkg-query >/dev/null; then
    printf '%s\n' 'Automatic dependency installation requires Debian 13 or Ubuntu 24.04/26.04 with APT.' >&2
    return 1
  fi
  if (( engine )); then
    if host_dependencies_package_installed docker-ce || host_dependencies_package_installed docker-ce-cli; then
      printf '%s\n' 'Existing Docker CE packages found without a usable CLI; automatic replacement refused.' >&2
      return 1
    fi
    packages+=(docker.io)
  fi
  if (( compose || buildx )); then
    if (( ! engine )) && host_dependencies_package_installed docker-ce-cli; then
      (( ! compose )) || packages+=(docker-compose-plugin)
      (( ! buildx )) || packages+=(docker-buildx-plugin)
    elif (( engine )) || host_dependencies_package_installed docker.io || host_dependencies_package_installed docker-cli; then
      if (( compose )); then
        case "$distro" in debian) packages+=(docker-compose) ;; ubuntu) packages+=(docker-compose-v2) ;; esac
      fi
      (( ! buildx )) || packages+=(docker-buildx)
    else
      printf '%s\n' 'Docker installation origin is unknown; missing plugins will not be installed from a different package source.' >&2
      return 1
    fi
  fi
  if (( nginx )); then
    for p in 80 443; do
      rc=0; requirements_port "$p" || rc=$?
      if (( rc != 0 )); then
        printf 'Cannot automatically install missing Nginx: TCP port %s is occupied or cannot be checked.\n' "$p" >&2
        return 1
      fi
    done
    packages+=(nginx)
  fi
  printf '%s\n' "${packages[@]}"
}

host_dependencies_root() {
  if (( EUID == 0 )); then "$@"; else sudo -n -- "$@"; fi
}

# Called only after approval. Recompute the plan to refuse changed conditions.
host_dependencies_install() {
  local mode="$1" approved="$2" log="$3" current package
  local -a packages=()
  current="$(host_dependencies_plan "$mode")" || return 1
  [[ "$current" == "$approved" && -n "$current" ]] || {
    printf '%s\n' 'Host dependency plan changed; no package installation attempted.' >&2; return 1
  }
  while IFS= read -r package; do
    case "$package" in
      docker.io|docker-compose|docker-compose-v2|docker-buildx|docker-compose-plugin|docker-buildx-plugin|nginx) packages+=("$package") ;;
      *) return 1 ;;
    esac
  done <<< "$current"
  # Use configured signed APT repositories; no removal, general upgrade,
  # repository/key changes or Docker group membership changes.
  if ! host_dependencies_root /usr/bin/apt-get -o APT::Update::Error-Mode=any update </dev/null >> "$log" 2>&1 ||
     ! host_dependencies_root /usr/bin/env DEBIAN_FRONTEND=noninteractive /usr/bin/apt-get \
       -y --no-remove --no-upgrade -o Dpkg::Options::=--force-confold install "${packages[@]}" </dev/null >> "$log" 2>&1; then
    printf 'Host dependency installation failed. See %s.\n' "$log" >&2; return 1
  fi
  for package in "${packages[@]}"; do
    if [[ "$package" == docker.io ]]; then
      if ! host_dependencies_root /usr/bin/systemctl start docker >> "$log" 2>&1; then
        printf 'Docker service startup failed. See %s.\n' "$log" >&2; return 1
      fi
      break
    fi
  done
}

host_dependencies_version_at_least() {
  local version="$1" major="$2" minor="$3" found_major found_minor
  [[ "$version" =~ ^v?([0-9]+)\.([0-9]+)(\.[0-9]+)?([-+~.[:alnum:]]*)$ ]] || return 1
  found_major="${BASH_REMATCH[1]}"; found_minor="${BASH_REMATCH[2]}"
  [[ "${#found_major}" -le 3 && "${#found_minor}" -le 3 ]] || return 1
  (( 10#$found_major > major || (10#$found_major == major && 10#$found_minor >= minor) ))
}

host_dependencies_validate() {
  local mode="$1" access="$2" version binary
  if ! version="$(docker_probe_command "$access" version --format '{{.Server.Version}}' 2>/dev/null)" ||
     ! host_dependencies_version_at_least "$version" 24 0; then
    printf '%s\n' 'Docker Engine 24.0 or newer is required.' >&2; return 1
  fi
  if ! version="$(docker_probe_command "$access" compose version --short 2>/dev/null)" ||
     ! host_dependencies_version_at_least "$version" 2 24; then
    printf '%s\n' 'Docker Compose 2.24 or newer is required (docker compose plugin).' >&2; return 1
  fi
  if [[ "$mode" == Development ]] && ! host_dependencies_buildx "$access"; then
    printf '%s\n' 'Docker Buildx plugin is required for Development image builds.' >&2; return 1
  fi
  if ! binary="$(host_dependencies_nginx)" || ! "$binary" -v >/dev/null 2>&1; then
    printf '%s\n' 'Nginx on the host is required and must have a working version command.' >&2; return 1
  fi
}

#!/usr/bin/env bash
# Read-only host inventory. No installation, privilege elevation or daemon changes.

requirements_emit() {
  local label="$1" status="$2" detail="$3"
  # Host-supplied values must not inject terminal controls or extra fields.
  detail="${detail//[[:cntrl:]]/ }"
  printf '%s\t%s\t%s\n' "$label" "$status" "${detail:-Unavailable}"
}

requirements_os_name() {
  local key value
  if [[ -r /etc/os-release ]]; then
    while IFS='=' read -r key value; do
      if [[ "$key" == PRETTY_NAME ]]; then
        value="${value#\"}"
        value="${value%\"}"
        printf '%s\n' "$value"
        return 0
      fi
    done < /etc/os-release
  fi
  return 1
}

requirements_tool() {
  local label="$1" executable="$2" binary output
  shift 2
  if [[ "$executable" == */* ]]; then
    binary="$executable"
    [[ -f "$binary" && -x "$binary" ]] || {
      requirements_emit "$label" MISSING 'Executable not found'
      return 0
    }
  elif ! binary="$(type -P "$executable")"; then
    requirements_emit "$label" MISSING 'Executable not found'
    return 0
  fi
  # Version commands only; never contact Docker daemon or use sudo.
  local -a runner=()
  if type -P timeout >/dev/null 2>&1; then runner=(timeout 5); fi
  if output="$("${runner[@]}" "$binary" "$@" 2>&1)"; then
    output="${output%%$'\n'*}"
    if [[ -n "$output" ]]; then
      requirements_emit "$label" FOUND "$output"
    else
      requirements_emit "$label" UNKNOWN 'Version command returned no output'
    fi
  else
    requirements_emit "$label" UNKNOWN 'Executable found; version check failed'
  fi
}

requirements_memory() {
  local key value unit rest total='' available=''
  if [[ -r /proc/meminfo ]]; then
    while read -r key value unit rest; do
      case "$key" in
        MemTotal:) total="$value" ;;
        MemAvailable:) available="$value" ;;
      esac
    done < /proc/meminfo
  fi
  if [[ "$total" =~ ^[0-9]+$ && "$available" =~ ^[0-9]+$ ]]; then
    requirements_emit 'Memory' INFO "$((10#$total / 1024)) MiB total, $((10#$available / 1024)) MiB available"
  elif [[ "$total" =~ ^[0-9]+$ ]]; then
    requirements_emit 'Memory' INFO "$((10#$total / 1024)) MiB total; available memory unknown"
  else
    requirements_emit 'Memory' UNKNOWN 'Cannot read memory information'
  fi
}

requirements_disk() {
  local directory="$1" output line fs blocks used available capacity mount
  if ! output="$(LC_ALL=C df -Pk -- "$directory" 2>/dev/null)"; then
    requirements_emit 'Disk space' UNKNOWN "Cannot read filesystem for $directory"
    return 0
  fi
  line="${output##*$'\n'}"
  read -r fs blocks used available capacity mount <<< "$line"
  if [[ "$available" =~ ^[0-9]+$ ]]; then
    requirements_emit 'Disk space' INFO "$((10#$available / 1024)) MiB free on $directory filesystem"
  else
    requirements_emit 'Disk space' UNKNOWN "Cannot parse filesystem information for $directory"
  fi
}

# Local TCP listener snapshot. 0 free, 1 listening, 2 unknown.
# This is advisory; Docker's actual bind and resource checks remain authoritative.
requirements_port() {
  local port="$1" output hex table sl addr remote state rest
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && (( 10#$port <= 65535 )) || return 2
  if type -P ss >/dev/null 2>&1; then
    if output="$(ss -H -ltn "sport = :$port" 2>/dev/null)"; then
      [[ -z "$output" ]] && return 0
      return 1
    fi
  fi
  printf -v hex '%04X' "$port"
  [[ -r /proc/net/tcp ]] || return 2
  for table in /proc/net/tcp /proc/net/tcp6; do
    [[ -e "$table" ]] || continue
    [[ -r "$table" ]] || return 2
    while read -r sl addr remote state rest; do
      if [[ "$state" == 0A && "${addr##*:}" == "$hex" ]]; then return 1; fi
    done < "$table" || return 2
  done
  return 0
}

# Find a fresh upstream candidate; a saved list of free ports becomes stale.
# Limit the automatic search to 100 ports. The caller may enter another port.
requirements_find_free_port() {
  local start="$1" candidate rc
  [[ "$start" =~ ^[1-9][0-9]{0,4}$ ]] && (( start >= 1024 && start <= 65535 )) || return 2
  for ((candidate=start; candidate<=65535 && candidate<start+100; candidate++)); do
    rc=0
    requirements_port "$candidate" || rc=$?
    case "$rc" in
      0) printf '%s\n' "$candidate"; return 0 ;;
      1) ;;
      *) return 2 ;;
    esac
  done
  return 1
}

requirements_default_ports() {
  local port label rc
  for port in 80 443 8080 8081; do
    case "$port" in
      80) label='HTTP port 80' ;;
      443) label='HTTPS port 443' ;;
      8080) label='Dev upstream 8080' ;;
      8081) label='Prod upstream 8081' ;;
    esac
    rc=0
    requirements_port "$port" || rc=$?
    case "$rc" in
      0) requirements_emit "$label" FREE 'No TCP listener detected' ;;
      1)
        if (( port == 80 || port == 443 )); then
          requirements_emit "$label" LISTENING 'Shared host port; service ownership not checked'
        else
          requirements_emit "$label" BUSY 'TCP listener detected; installation will suggest a free port'
        fi ;;
      *) requirements_emit "$label" UNKNOWN 'Cannot inspect local TCP listeners' ;;
    esac
  done
}

requirements_collect_system() {
  local kernel architecture release os
  kernel="$(uname -s 2>/dev/null || true)"
  architecture="$(uname -m 2>/dev/null || true)"
  release="$(uname -r 2>/dev/null || true)"
  os="$(requirements_os_name || true)"
  case "$kernel" in
    Linux) requirements_emit 'Operating system' INFO "${os:-Linux}" ;;
    '') requirements_emit 'Operating system' UNKNOWN 'Cannot detect operating system' ;;
    *) requirements_emit 'Operating system' UNSUPPORTED "$kernel (Linux required)" ;;
  esac
  requirements_emit 'Kernel' INFO "${release:-Unknown}"
  requirements_emit 'Architecture' INFO "${architecture:-Unknown}"
  requirements_emit 'Bash' INFO "$BASH_VERSION"
  if (( EUID == 0 )); then
    requirements_emit 'Privileges' INFO 'Running as root'
  elif type -P sudo >/dev/null 2>&1; then
    requirements_emit 'Privileges' INFO "UID $EUID; sudo found (authorization not checked)"
  else
    requirements_emit 'Privileges' INFO "UID $EUID; sudo not found"
  fi
}

requirements_collect_resources() {
  local cores base
  cores="$(nproc 2>/dev/null || true)"
  if [[ "$cores" =~ ^[1-9][0-9]*$ ]]; then
    requirements_emit 'CPU' INFO "$cores logical CPUs available"
  else
    requirements_emit 'CPU' UNKNOWN 'Logical CPU count unavailable'
  fi
  requirements_memory

  # Before an instance path is selected, measure the default runtime filesystem.
  base=/opt/fluidweb
  [[ -d "$base" ]] || base=/opt
  [[ -d "$base" ]] || base=/
  requirements_disk "$base"
  if [[ -w "$base" && -x "$base" ]]; then
    requirements_emit 'Runtime path access' INFO "$base appears writable for current user"
  else
    requirements_emit 'Runtime path access' INFO "$base is not writable by current user"
  fi
}

requirements_collect_dependencies() {
  local nginx
  requirements_tool 'Docker CLI' docker --version
  if type -P docker >/dev/null 2>&1; then
    requirements_tool 'Docker Compose' docker compose version --short
    requirements_tool 'Docker Buildx' docker buildx version
  else
    requirements_emit 'Docker Compose' UNKNOWN 'Docker CLI missing; plugin not checked'
    requirements_emit 'Docker Buildx' UNKNOWN 'Docker CLI missing; plugin not checked'
  fi
  nginx="$(type -P nginx || true)"
  if [[ -z "$nginx" && -x /usr/sbin/nginx ]]; then nginx=/usr/sbin/nginx; fi
  requirements_tool 'Nginx (host)' "${nginx:-nginx}" -v
  local rc=0
  docker_access_probe direct || rc=$?
  case "$rc" in
    0) requirements_emit 'Docker daemon' OK 'Local daemon accessible' ;;
    2) requirements_emit 'Docker daemon' DENIED 'Permission denied; sudo can be requested during installation' ;;
    3) requirements_emit 'Docker daemon' MISSING 'Docker CLI not installed' ;;
    *) requirements_emit 'Docker daemon' UNAVAILABLE 'Local daemon not reachable' ;;
  esac
}

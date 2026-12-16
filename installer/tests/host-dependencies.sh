#!/usr/bin/env bash
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/installer/lib/docker.sh"
source "$ROOT/installer/lib/requirements.sh"
source "$ROOT/installer/lib/host_dependencies.sh"
host_dependencies_version_at_least 24.0.0 24 0
host_dependencies_version_at_least v5.8.1 2 24
host_dependencies_version_at_least 2.24.0 2 24
if host_dependencies_version_at_least 2.23.9 2 24; then exit 1; fi
if host_dependencies_version_at_least invalid 2 24; then exit 1; fi
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
host_dependencies_os() { printf '%s\n' debian; }
host_dependencies_nginx() { return 1; }
host_dependencies_package_installed() { return 1; }
requirements_port() { return 0; }
docker_compose_probe() { return 1; }
host_dependencies_buildx() { return 1; }
type() {
  if [[ "$*" == '-P docker' ]]; then
    [[ "${HAVE_DOCKER:-0}" == 1 ]]; return
  fi
  builtin type "$@"
}
[[ "$(host_dependencies_plan Development)" == $'docker.io\ndocker-compose\ndocker-buildx\nnginx' ]]
[[ "$(host_dependencies_plan Production)" == $'docker.io\ndocker-compose\nnginx' ]]
(
  host_dependencies_os() { printf '%s\n' ubuntu; }
  [[ "$(host_dependencies_plan Development)" == $'docker.io\ndocker-compose-v2\ndocker-buildx\nnginx' ]]
)
(
  requirements_port() { return 1; }
  if host_dependencies_plan Development >/dev/null 2>&1; then exit 1; fi
)
(
  HAVE_DOCKER=1
  host_dependencies_package_installed() { [[ "$1" == docker-ce-cli ]]; }
  [[ "$(host_dependencies_plan Development)" == $'docker-compose-plugin\ndocker-buildx-plugin\nnginx' ]]
)
(
  HAVE_DOCKER=1
  if host_dependencies_plan Development >/dev/null 2>&1; then exit 1; fi
)
(
  HAVE_DOCKER=1
  docker_compose_probe() { return 0; }
  host_dependencies_buildx() { return 0; }
  host_dependencies_nginx() { printf '%s\n' /usr/sbin/nginx; }
  [[ -z "$(host_dependencies_plan Development)" ]]
)
(
  host_dependencies_root() { printf '%s\n' "$*" >> "$fixture/commands"; }
  plan="$(host_dependencies_plan Development)"
  host_dependencies_install Development "$plan" "$fixture/log"
  grep -Fxq '/usr/bin/apt-get -o APT::Update::Error-Mode=any update' "$fixture/commands"
  grep -Fxq '/usr/bin/env DEBIAN_FRONTEND=noninteractive /usr/bin/apt-get -y --no-remove --no-upgrade -o Dpkg::Options::=--force-confold install docker.io docker-compose docker-buildx nginx' "$fixture/commands"
  grep -Fxq '/usr/bin/systemctl start docker' "$fixture/commands"
  before="$(cat "$fixture/commands")"
  if host_dependencies_install Development nginx "$fixture/log" 2>/dev/null; then exit 1; fi
  [[ "$(cat "$fixture/commands")" == "$before" ]]
)
(
  # A failed APT update must stop before package installation or daemon start.
  host_dependencies_root() { printf '%s\n' "$*" >> "$fixture/failure"; return 1; }
  plan="$(host_dependencies_plan Development)"
  if host_dependencies_install Development "$plan" "$fixture/log" 2>/dev/null; then exit 1; fi
  [[ "$(wc -l < "$fixture/failure")" == 1 ]]
)
printf '%s\n' 'Host dependencies tests passed (no package changes).'

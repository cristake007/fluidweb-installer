#!/usr/bin/env bash
# Offline check of the Development frontend Compose call.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/lib/frontend.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
directory="$fixture/fluidweb-dev"
mkdir -- "$directory"
DOCKER_ACCESS=direct
docker_install_command() { pwd -P; printf '%s\n' "$*"; }

# Buildx refuses a Dockerfile outside both the build context and the working
# directory, so Compose must run from the instance, wherever the installer is.
cd -- "$ROOT"
output="$(frontend_compose fluidweb-dev "$directory" build frontend)"
[[ "$(head -n 1 <<< "$output")" == "$(realpath -e -- "$directory")" ]]
[[ "$output" == *'--project-name fluidweb-dev'*'build frontend' ]]
[[ "$PWD" == "$ROOT" ]]
# A missing instance directory stops before Docker is called.
if output="$(frontend_compose fluidweb-dev "$fixture/missing" build frontend 2>/dev/null)"; then exit 1; fi
[[ -z "$output" ]]
printf '%s\n' 'Frontend Compose tests passed.'

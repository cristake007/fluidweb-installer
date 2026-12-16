#!/usr/bin/env bash
# Explicit real-Docker test. Creates one uniquely named disposable instance only.
set -Eeuo pipefail
[[ "${1:-}" == --disposable ]] || { echo 'Usage: bash scripts/tests/backend-docker.sh --disposable' >&2; exit 2; }
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/lib/docker.sh"
source "$ROOT/scripts/lib/requirements.sh"
source "$ROOT/scripts/lib/instance_config.sh"
source "$ROOT/scripts/lib/database.sh"
source "$ROOT/scripts/lib/application.sh"
source "$ROOT/scripts/lib/backend.sh"
source "$ROOT/scripts/lib/reinstall.sh"
fixture="$(mktemp -d)"
name="fw-test-$(id -u)-$$"
runtime="$fixture/$name"
cleanup() {
  local rc=$? state
  # Only remove the exact resources that the existing ownership verifier recognizes.
  if [[ -d "$runtime" ]] && reinstall_check_runtime "$name" "$runtime" "$ROOT" &&
     state="$(reinstall_check_resources "$name" "$runtime")"; then
    if [[ "$state" == present:* ]]; then
      docker_install_command "$DOCKER_ACCESS" container rm -f "${state#present:}" || { echo "Test resources preserved at $runtime"; return; }
      state=present
    fi
    if [[ "$state" == present ]]; then
      database_compose "$name" "$runtime" down --volumes || { echo "Test resources preserved at $runtime"; return; }
    fi
    rm -rf -- "$fixture"
  else
    printf 'Test diagnostic directory preserved: %s\n' "$fixture" >&2
  fi
  return "$rc"
}
trap cleanup EXIT
frontend="$(requirements_find_free_port 8080)"
instance_prepare Development "$name" "$runtime" fluidweb.localhost "$frontend" "$ROOT"
# Use the actual application repository. An optional verified local checkout
# keeps CI independent of network access during Docker provisioning.
if [[ -n "${FLUIDWEB_TEST_APP_SOURCE:-}" ]]; then
  application_checkout_valid "$FLUIDWEB_TEST_APP_SOURCE"
  git clone --local --no-hardlinks --branch "$APPLICATION_BRANCH" -- "$FLUIDWEB_TEST_APP_SOURCE" "$runtime/source"
  git -C "$runtime/source" remote set-url origin "$APPLICATION_REPOSITORY"
  application_source "$runtime" >/dev/null
else
  application_prepare "$runtime"
fi
database_install "$name" "$runtime" "$ROOT"
backend_install "$name" "$runtime" "$ROOT"
identity="$(backend_runtime_identity)"
port="$(sed -n 's/^FLUIDWEB_BACKEND_PORT=//p' "$runtime/backend.env")"
[[ "$identity" != 0:* && "$port" != "$frontend" ]]
curl -fsS --max-time 10 "http://127.0.0.1:$port/api/health/live"
curl -fsS --max-time 10 "http://127.0.0.1:$port/api/health/ready"
# Inspect the actual JVM process credentials, not just the UID of docker exec.
backend_compose "$name" "$runtime" "$ROOT" exec -T backend bash -c '
  found=0
  for proc in /proc/[0-9]*/comm; do
    [[ -r "$proc" ]] || continue
    if [[ "$(cat "$proc" 2>/dev/null || true)" == java ]]; then
      found=1
      awk -v expected="$FLUIDWEB_RUNTIME_UID" '"'"'$1=="Uid:" { if ($2!=expected || $3!=expected) exit 1; seen=1 } END { if (!seen) exit 1 }'"'"' "${proc%/comm}/status" || exit 1
    fi
  done
  (( found ))
'
[[ "$(stat -c %a "$runtime/secrets/database-password")" == 600 ]]
printf '\n[PASS] Java HTTP/JDBC readiness, non-root JVM, protected host secret (operator UID %s)\n' "$(id -u)"
# Exercise the exact supported destructive reset for this disposable test only.
database_reinstall "$name" "$runtime" "$ROOT" "$name"
backend_install "$name" "$runtime" "$ROOT"
[[ "$(cat "$runtime/backend.ready")" == BACKEND_STATE=ready ]]
printf '[PASS] Verified Clean reinstall (operator UID %s)\n' "$(id -u)"

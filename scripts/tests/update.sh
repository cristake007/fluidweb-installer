#!/usr/bin/env bash
# Development update scope: documentation never blocks an update, unknown
# paths that may affect the application stay refused. Local Git only.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
SCRIPT_DIR="$ROOT/scripts"
for lib in log application update; do source "$SCRIPT_DIR/lib/$lib.sh"; done
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
repo="$fixture/repo"
git init -q -b dev "$repo"
g() { git -C "$repo" -c user.name=test -c user.email=test@example.invalid "$@"; }
mkdir -p "$repo/backend" "$repo/frontend" "$repo/docker/backend" "$repo/docker/production"
printf 'x\n' > "$repo/backend/pom.xml"
printf 'x\n' > "$repo/frontend/package.json"
g add -A; g commit -qm base
base="$(g rev-parse HEAD)"
# Change the given paths on a fresh commit from base; print the scope.
scope_of() {
  local path rc=0 out
  g checkout -q --detach "$base"
  for path in "$@"; do
    mkdir -p "$repo/$(dirname -- "$path")"
    printf '%s\n' "$RANDOM" >> "$repo/$path"
  done
  g add -A; g commit -qm change
  out="$(update_scope "$repo" "$base" "$(g rev-parse HEAD)" 2>&1)" || rc=$?
  printf '%s:%s\n' "$rc" "$out"
}
expect() {
  local expected="$1" actual
  shift
  actual="$(scope_of "$@")"
  [[ "$actual" == "$expected" ]] || { printf 'Paths %s: got %s, expected %s\n' "$*" "$actual" "$expected" >&2; exit 1; }
}
expect 0:metadata CLAUDE.md
expect 0:metadata CLAUDE.md README.md AGENTS.md docs/x.md
expect 0:backend CLAUDE.md backend/pom.xml
expect 0:both CLAUDE.md docker/backend/Dockerfile frontend/package.json
expect 0:metadata docker/production/Dockerfile docker/production/fluidweb-admin
expect 0:metadata .github/workflows/verify-and-publish.yml
# Unknown paths that may affect the application stay refused.
expect '1:Unsupported update path: Makefile' Makefile
expect '1:Unsupported update path: scripts/build.sh' CLAUDE.md scripts/build.sh
expect '1:Unsupported update path: config/app.md' config/app.md
expect '1:Unsupported update path: docker/entrypoint.sh' docker/entrypoint.sh
expect '1:Runtime configuration change requires a dedicated upgrade: compose.yaml' compose.yaml
printf '%s\n' 'Update scope tests passed.'

# The real application history, read-only, when a local clone is present.
app="${FLUIDWEB_APP_REPO:-$ROOT/../fluidweb}"
if git -C "$app" rev-parse --verify -q '60dbf8f^{commit}' >/dev/null &&
   target="$(git -C "$app" rev-parse --verify -q 'refs/remotes/origin/dev^{commit}')"; then
  old="$(git -C "$app" rev-parse '60dbf8f^{commit}')"
  scope="$(update_scope "$app" "$old" "$target")"
  [[ "$scope" == both ]]
  printf 'Update 60dbf8f..origin/dev (%s): %s\n' "${target:0:7}" "$scope"
else
  printf '%s\n' 'Skipped 60dbf8f..origin/dev: no local fluidweb clone with that history.'
fi

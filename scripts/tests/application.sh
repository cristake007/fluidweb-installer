#!/usr/bin/env bash
# Offline application checkout and update scope contract.
set -Eeuo pipefail
ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)"
source "$ROOT/scripts/lib/progress.sh"
source "$ROOT/scripts/lib/application.sh"
# The installer distribution owns templates and orchestration, not app sources.
[[ -z "$(git -C "$ROOT" ls-files -- backend frontend docker)" ]]

source "$ROOT/scripts/lib/update.sh"
fixture="$(mktemp -d)"
trap 'rm -rf -- "$fixture"' EXIT
directory="$fixture/fluidweb-dev"
app="$directory/source"
mkdir -p "$app/backend" "$app/docker/backend" "$app/docker/frontend" "$app/docs"
touch "$app/backend/pom.xml" "$app/docker/backend/Dockerfile" "$app/docker/frontend/Dockerfile"
git -C "$app" init -q -b dev
git -C "$app" config user.name Fixture
git -C "$app" config user.email fixture@example.invalid
git -C "$app" remote add origin "$APPLICATION_REPOSITORY"
git -C "$app" add .
git -C "$app" commit -qm initial
[[ "$(application_source "$directory")" == "$app" ]]
application_prepare "$directory"
old="$(update_revision "$app" HEAD)"
printf 'documentation\n' > "$app/docs/README.md"
git -C "$app" add docs
git -C "$app" commit -qm docs
doc="$(update_revision "$app" HEAD)"
[[ "$(update_scope "$app" "$old" "$doc")" == metadata ]]
printf 'backend\n' > "$app/backend/pom.xml"
git -C "$app" add backend
git -C "$app" commit -qm backend
new="$(update_revision "$app" HEAD)"
[[ "$(update_scope "$app" "$doc" "$new")" == backend ]]
update_worktree_clean "$app" backend
printf 'local edit\n' >> "$app/backend/pom.xml"
if update_worktree_clean "$app" backend; then exit 1; fi
if update_scope "$app" "$new" "$old" >/dev/null 2>&1; then exit 1; fi
git -C "$app" remote set-url origin https://github.com/cristake007/fluidweb-installer.git
if application_source "$directory" >/dev/null 2>&1; then exit 1; fi
git -C "$app" remote set-url origin "$APPLICATION_REPOSITORY"
git -C "$app" switch -qc feature
if application_source "$directory" >/dev/null 2>&1; then exit 1; fi
printf '%s\n' 'Application repository separation tests passed.'

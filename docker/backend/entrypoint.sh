#!/usr/bin/env bash
# Container-only bootstrap: give the application a private secret copy and
# writable cache/build mounts, then drop privileges before Java/Maven starts.
set -Eeuo pipefail
umask 077
uid="${FLUIDWEB_RUNTIME_UID:?Missing runtime UID}"
gid="${FLUIDWEB_RUNTIME_GID:?Missing runtime GID}"
[[ "$uid" =~ ^[1-9][0-9]*$ && "$gid" =~ ^[0-9]+$ ]] || exit 1
[[ "$(id -u)" == 0 ]] || exit 1
for path in /cache /app/target; do
  [[ -d "$path" && ! -L "$path" ]] || exit 1
  # These are exact, dedicated bind mount roots, never recursive source chown.
  chown --no-dereference "$uid:$gid" "$path"
  chmod 0700 "$path"
done
install -d -m 0700 -o "$uid" -g "$gid" /run/fluidweb/private
install -m 0600 -o "$uid" -g "$gid" /run/secrets/database-password /run/fluidweb/private/database-password
export HOME=/cache
export MAVEN_OPTS="-Duser.home=/cache"
if ! setpriv --reuid "$uid" --regid "$gid" --clear-groups -- test -r /app/pom.xml; then
  printf '%s\n' 'The non-root container identity cannot read the backend workspace. Source permissions were not changed.' >&2
  exit 1
fi
exec setpriv --reuid "$uid" --regid "$gid" --clear-groups --no-new-privs -- "$@"

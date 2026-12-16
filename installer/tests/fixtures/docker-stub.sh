#!/usr/bin/env bash
set -eu
# Only the commands expected from the installer are simulated. No Docker calls.
if [[ "${1:-}" == --host ]]; then
  [[ "$2" == unix:///var/run/docker.sock ]] || exit 1
  shift 2
fi
case "${1:-}" in
  --version|version) printf '%s\n' '29.1.0' ;;
  ps|volume|network)
    if [[ "${FAKE_DB_FAILURE:-}" == collision ]]; then printf '%s\n' foreign-resource; fi
    ;;
  compose)
    shift
    if [[ "${1:-}" == version ]]; then printf '%s\n' '5.8.1'; exit 0; fi
    [[ "$1" == --project-name && "$3" == --project-directory && "$5" == --env-file && ( "$6" == /dev/null || "$6" == "$4/.env" ) && "$7" == -f ]] || exit 1
    [[ -f "$8" ]] || exit 1
    if [[ "$6" != /dev/null ]]; then grep -qx 'POSTGRES_IMAGE=postgres:18.7-trixie' "$6" || exit 1; fi
    shift 8
    case "$1" in
      config) [[ "$2" == --quiet ]] ;;
      up) [[ "${FAKE_DB_FAILURE:-}" != startup && "$*" == 'up -d --wait --wait-timeout 180 db' ]] ;;
      exec)
        [[ "$2 $3 $4 $5" == '-T --user postgres db' ]] || exit 1
        shift 5
        case "$1" in
          psql)
            sql="$(cat)"
            [[ "$sql" == *'CREATE ROLE fluidweb LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION PASSWORD '* && "$sql" == *'ALTER DATABASE fluidweb OWNER TO fluidweb;'* ]] || exit 1
            if [[ "${FAKE_DB_FAILURE:-}" == role ]]; then printf '%s\n' "$sql" >&2; exit 1; fi
            ;;
          sh)
            IFS= read -r pw
            [[ "$pw" =~ ^[0-9a-f]{64}$ && "$*" == *180007* && "$*" != *"$pw"* ]] || exit 1
            [[ "${FAKE_DB_FAILURE:-}" != auth ]] || exit 1
            printf '%s\n' t
            ;;
          *) exit 1 ;;
        esac ;;
      *) exit 1 ;;
    esac ;;
  *) exit 1 ;;
esac

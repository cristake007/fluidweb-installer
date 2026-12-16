#!/usr/bin/env bash
set -eu
# Only the commands expected from the installer are simulated. No Docker calls.
if [[ "${1:-}" == --host ]]; then
  [[ "$2" == unix:///var/run/docker.sock ]] || exit 1
  shift 2
fi
case "${1:-}" in
  --version|version) printf '%s\n' '29.1.0' ;;
  buildx) [[ "$2" == version ]] && printf '%s\n' 'github.com/docker/buildx v0.39.1' ;;
  ps|volume|network)
    if [[ "${FAKE_DB_FAILURE:-}" == collision ]]; then printf '%s\n' foreign-resource; fi
    ;;
  compose)
    shift
    if [[ "${1:-}" == version ]]; then printf '%s\n' '5.8.1'; exit 0; fi
    [[ "$1" == --project-name && "$3" == --project-directory && "$5" == --env-file && ( "$6" == /dev/null || "$6" == "$4/.env" ) ]] || exit 1
    # Explicit simulation of the backend's Compose overlay and Java health checks.
    if [[ "$7" == --env-file ]]; then
      [[ "$8" == "$4/backend.env" && -f "$8" && "$9" == -f && "${10}" == "$4/compose.yaml" && "${11}" == -f && "${12}" == "$4/compose.backend.yaml" ]] || exit 1
      grep -Fqx "FLUIDWEB_BACKEND_SOURCE='$FAKE_BACKEND_SOURCE'" "$8" || exit 1
      grep -qx "FLUIDWEB_BACKEND_UID=$([[ $(id -u) == 0 ]] && echo 10001 || id -u)" "$8" || exit 1
      grep -qx "FLUIDWEB_BACKEND_GID=$([[ $(id -u) == 0 ]] && echo 10001 || id -g)" "$8" || exit 1
      grep -Eq '^FLUIDWEB_BACKEND_PORT=9[0-9]{3}
        config) [[ "$2" == --quiet ]] ;;
        build) [[ "$*" == 'build backend' && "${FAKE_BACKEND_FAILURE:-}" != build ]] ;;
        up) [[ "$*" == 'up -d --no-deps --wait --wait-timeout 600 backend' && "${FAKE_BACKEND_FAILURE:-}" != startup ]] ;;
        exec) [[ "$*" == "exec -T --user $([[ $(id -u) == 0 ]] && echo 10001:10001 || printf '%s:%s' "$(id -u)" "$(id -g)") backend curl -fsS --max-time 10 http://127.0.0.1:9080/api/health/ready" ]] ;;
        logs) [[ "$*" == 'logs --no-color --tail 100 backend' ]] ;;
        *) exit 1 ;;
      esac
      exit
    fi
    [[ "$7" == -f && -f "$8" ]] || exit 1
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
 "$8" || exit 1
      shift 12
      case "$1" in
        config) [[ "$2" == --quiet ]] ;;
        build) [[ "$*" == 'build backend' && "${FAKE_BACKEND_FAILURE:-}" != build ]] ;;
        run)
          [[ "$*" == 'run --rm --no-deps -T backend composer update --no-interaction --prefer-dist' ||
             "$*" == 'run --rm --no-deps -T backend composer install --no-interaction --prefer-dist' ]] || exit 1
          mkdir -p "$FAKE_BACKEND_SOURCE/bin" "$FAKE_BACKEND_SOURCE/public" "$FAKE_BACKEND_SOURCE/src"
          touch "$FAKE_BACKEND_SOURCE/composer.lock" "$FAKE_BACKEND_SOURCE/bin/console" "$FAKE_BACKEND_SOURCE/public/index.php" "$FAKE_BACKEND_SOURCE/src/Kernel.php"
          ;;
        up) [[ "$*" == 'up -d --no-deps --wait --wait-timeout 120 backend' ]] ;;
        exec) [[ "$2 $3 $4" == '-T backend php' ]] ;;
        *) exit 1 ;;
      esac
      exit
    fi
    [[ "$7" == -f && -f "$8" ]] || exit 1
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

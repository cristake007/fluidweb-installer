#!/usr/bin/env bash
# Development frontend; native Angular scaffold and Docker-only toolchain.
frontend_compose() (
  local name="$1" directory="$2"
  shift 2
  unset COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES COMPOSE_ENV_FILES POSTGRES_IMAGE
  unset FLUIDWEB_FRONTEND_ROOT FLUIDWEB_FRONTEND_DOMAIN FLUIDWEB_FRONTEND_PORT
  # The Dockerfile is outside the build context. Buildx reads such files only
  # below the working directory, so do not depend on where the installer started.
  cd -- "$directory" || return 1
  docker_install_command "$DOCKER_ACCESS" compose --project-name "$name" \
    --project-directory "$directory" --env-file "$directory/.env" --env-file "$directory/frontend.env" \
    -f "$directory/compose.yaml" -f "$directory/compose.frontend.yaml" "$@"
)

frontend_initialize() {
  local root="$1" log="$2" item
  [[ -d "$root/frontend" && ! -L "$root/frontend" && -O "$root/frontend" ]] || return 1
  if [[ -f "$root/frontend/package.json" ]]; then
    [[ -f "$root/frontend/package-lock.json" && -f "$root/frontend/angular.json" && -d "$root/frontend/src" ]] || {
      echo 'Existing Angular workspace is incomplete; no source files were overwritten.' >&2; return 1
    }
    return 0
  fi
  for item in package-lock.json angular.json tsconfig.json tsconfig.app.json src public; do
    [[ ! -e "$root/frontend/$item" && ! -L "$root/frontend/$item" ]] || {
      echo 'Partial Angular workspace exists; no source files were overwritten.' >&2; return 1
    }
  done
  docker_install_command "$DOCKER_ACCESS" run --rm --user "$(id -u):$(id -g)" \
    -e HOME=/tmp -e CI=true -e NG_CLI_ANALYTICS=false \
    --mount "type=bind,source=$root/frontend,target=/workspace" \
    --workdir /tmp node:26.15.0-bookworm-slim sh -ec '
      npx --yes @angular/cli@22.3.1 new fluidweb --defaults --skip-git --skip-tests --routing=false --ssr=false --style=css --package-manager=npm --skip-install
      cd /tmp/fluidweb
      npm install --package-lock-only --no-audit --no-fund
      mkdir -p public
      for item in angular.json tsconfig.json tsconfig.app.json src public package-lock.json package.json; do
        [ ! -e "$item" ] || cp -a "$item" /workspace/
      done
    ' >> "$log" 2>&1 || { echo "Angular CLI initialization failed. See $log." >&2; return 1; }
  [[ -f "$root/frontend/package-lock.json" && -f "$root/frontend/angular.json" && -d "$root/frontend/src" ]]
}

frontend_install() (
  umask 077
  local name="$1" directory="$2" root="$3" callback="${4:-}" domain port file
  local log="$directory/frontend.log"
  [[ "$(cat "$directory/backend.ready" 2>/dev/null)" == BACKEND_STATE=ready ]] || return 1
  local installer_root
  installer_root="$(realpath -e -- "$root")" || return 1
  root="$(application_source "$directory")" || return 1
  [[ "$root" != *"'"* && "$root" != *\\* && "$root" != *$'\n'* && "$root" != *$'\r'* && "$root" != *,* ]] || return 1
  [[ -d "$root/frontend" && -f "$root/docker/frontend/Dockerfile" ]] || return 1
  domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)" || return 1
  valid_instance_host Development "$domain" || return 1
  port="$(instance_conf_value "$directory/instance.conf" FRONTEND_PORT)" || return 1
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && (( port >= 1024 && port <= 65535 )) || return 1
  requirements_port "$port" || { echo 'Frontend upstream port is no longer available.' >&2; return 1; }
  for file in compose.frontend.yaml frontend.env frontend.log frontend.ready; do
    [[ ! -e "$directory/$file" && ! -L "$directory/$file" ]] || { echo 'Frontend files already exist; use Clean reinstall.' >&2; return 1; }
  done
  (set -C
    cat "$installer_root/scripts/templates/compose/frontend.yaml" > "$directory/compose.frontend.yaml" &&
    printf "FLUIDWEB_FRONTEND_ROOT='%s'\nFLUIDWEB_FRONTEND_DOMAIN=%s\nFLUIDWEB_FRONTEND_PORT=%s\n" "$root" "$domain" "$port" > "$directory/frontend.env" &&
    : > "$log"
  ) || return 1
  frontend_initialize "$root" "$log" || return 1
  frontend_compose "$name" "$directory" config --quiet >> "$log" 2>&1 || { echo "Frontend Compose configuration failed. See $log." >&2; return 1; }
  operation_progress "$callback" 1 4
  frontend_compose "$name" "$directory" build frontend >> "$log" 2>&1 || { echo "Frontend image build failed. See $log." >&2; return 1; }
  operation_progress "$callback" 2 4
  if ! frontend_compose "$name" "$directory" up -d --no-deps --wait --wait-timeout 300 frontend >> "$log" 2>&1; then
    frontend_compose "$name" "$directory" logs --no-color --tail 100 frontend >> "$log" 2>&1 || true
    echo "Angular startup failed. See $log." >&2; return 1
  fi
  operation_progress "$callback" 3 4
  frontend_compose "$name" "$directory" exec -T frontend node -e "fetch('http://127.0.0.1:4200/').then(async r=>{if(!r.ok||!(await r.text()).includes('<app-root>'))process.exit(1)}).catch(()=>process.exit(1))" >> "$log" 2>&1 || return 1
  (set -C; printf '%s\n' FRONTEND_STATE=ready > "$directory/frontend.ready") || return 1
  operation_progress "$callback" 4 4
)

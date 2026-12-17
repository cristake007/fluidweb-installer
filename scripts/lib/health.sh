#!/usr/bin/env bash
# Read-only instance diagnostics. Never start, restart or repair a service.

health_database_query() (
  set +x
  local id="$1" directory="$2" password result file="$2/secrets/database-password"
  [[ -d "$directory/secrets" && ! -L "$directory/secrets" && -O "$directory/secrets" &&
     -f "$file" && ! -L "$file" && -O "$file" && "$(stat -c %a -- "$file")" == 600 ]] || return 1
  IFS= read -r password < "$file" || return 1
  [[ "$password" =~ ^[0-9a-f]{64}$ ]] || return 1
  # The application password travels on stdin only. A nonempty application
  # schema is valid here, unlike the initial provisioning check.
  result="$(printf '%s\n' "$password" | docker_install_command "$DOCKER_ACCESS" exec -i --user postgres "$id" \
    sh -c 'IFS= read -r PGPASSWORD || exit 1; export PGPASSWORD PGCONNECT_TIMEOUT=5; export PGOPTIONS="-c statement_timeout=5000 -c default_transaction_read_only=on"; exec psql -X -w -At -v ON_ERROR_STOP=1 -h 127.0.0.1 -U fluidweb -d fluidweb -c "$1"' sh \
    "SELECT current_user = 'fluidweb' AND current_database() = 'fluidweb' AND NOT (rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication) FROM pg_roles WHERE rolname=current_user;" 2>/dev/null)" || return 1
  [[ "$result" == t ]]
)

health_backend_http() {
  local id="$1" endpoint="$2" result
  case "$endpoint" in live|ready) ;; *) return 2 ;; esac
  result="$(docker_install_command "$DOCKER_ACCESS" exec "$id" curl -fsS --max-time 10 "http://127.0.0.1:9080/api/health/$endpoint" 2>/dev/null)" || return 1
  [[ "$result" == '{"status":"UP"}' ]]
}

health_frontend_http() {
  docker_install_command "$DOCKER_ACCESS" exec "$1" node -e '
    fetch("http://127.0.0.1:4200/",{signal:AbortSignal.timeout(10000),redirect:"manual"})
      .then(async r=>{if(r.status!==200||!(await r.text()).includes("<app-root>"))process.exit(1)})
      .catch(()=>process.exit(1))
  ' >/dev/null 2>&1
}

health_production_frontend_http() {
  local response
  response="$(docker_install_command "$DOCKER_ACCESS" exec "$1" curl -fsS --max-time 10 http://127.0.0.1:9080/ 2>/dev/null)" || return 1
  [[ "$response" == *'<app-root'* ]]
}

health_nginx_vhost() {
  local name="$1" directory="$2" file="/etc/nginx/conf.d/fluidweb-$1.conf" environment
  [[ -f "$file" && ! -L "$file" && "$(stat -c %u -- "$file")" == 0 &&
     -f "$directory/nginx.conf" && ! -L "$directory/nginx.conf" && -O "$directory/nginx.conf" ]] || return 1
  environment="$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" || return 1
  [[ "$(head -n 1 -- "$file")" == "# Managed FluidWeb $environment instance: $name" ]] || return 1
  # During a Production update the installed vhost is the maintenance copy.
  if [[ -n "${nginx_check_token:-}" ]]; then cmp -s -- "$file" "$directory/nginx-maintenance.conf"
  else cmp -s -- "$file" "$directory/nginx.conf"; fi
}

health_nginx_http() {
  local domain="$1" path="$2" kind="$3" response body
  valid_instance_host Development "$domain" || return 1
  # Prefer the host HTTP client if present. Otherwise reuse the existing
  # isolated Node probe, using only an image already available locally.
  if type -P curl >/dev/null 2>&1; then
    response="$(curl --noproxy '*' --silent --show-error --fail --max-time 10 --max-filesize 2000000 \
      -H "Host: $domain" -w '\n%{http_code}' "http://127.0.0.1$path" 2>/dev/null)" || return 1
    [[ "${response##*$'\n'}" == 200 ]] || return 1
    body="${response%$'\n'*}"
    case "$kind" in
      angular) [[ "$body" == *'<app-root>'* ]] ;;
      api) [[ "$body" == '{"status":"UP"}' ]] ;;
      *) return 2 ;;
    esac
  else
    nginx_http_check "$domain" "$path" "$kind" local-only >/dev/null 2>&1
  fi
}

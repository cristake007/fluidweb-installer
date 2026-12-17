#!/usr/bin/env bash
# Host Nginx Development vhost, exact instance name and validated upstreams.
nginx_backend_port() {
  local file="$1/backend.env" port
  port="$(instance_conf_value "$file" FLUIDWEB_BACKEND_PORT)" || return 1
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && (( port >= 1024 && port <= 65535 )) || return 1
  printf '%s\n' "$port"
}

nginx_render() {
  local name="$1" directory="$2" root="$3" domain frontend backend access_rules=""
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ ]] || return 1
  domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)" || return 1
  valid_instance_host Development "$domain" || return 1
  frontend="$(instance_conf_value "$directory/instance.conf" FRONTEND_PORT)" || return 1
  [[ "$frontend" =~ ^[1-9][0-9]{0,4}$ ]] && (( frontend >= 1024 && frontend <= 65535 )) || return 1
  backend="$(nginx_backend_port "$directory")" || return 1
  [[ "$frontend" != "$backend" ]] || return 1
  if instance_is_local_host "$domain"; then
    access_rules='allow 127.0.0.1; allow ::1; deny all;'
  fi
  sed -e "s/__ACCESS_RULES__/$access_rules/g" -e "s/__FLUIDWEB_INSTANCE__/$name/g" -e "s/__FLUIDWEB_DOMAIN__/$domain/g" \
      -e "s/__FRONTEND_PORT__/$frontend/g" -e "s/__BACKEND_PORT__/$backend/g" \
      "$root/scripts/templates/nginx/fluidweb.conf.template"
}

nginx_render_production() {
  local name="$1" directory="$2" root="$3" domain port
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ ]] || return 1
  domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)" || return 1
  valid_domain "$domain" || return 1
  port="$(instance_conf_value "$directory/instance.conf" FRONTEND_PORT)" || return 1
  [[ "$port" =~ ^[1-9][0-9]{0,4}$ ]] && (( port >= 1024 && port <= 65535 )) || return 1
  sed -e "s|__FLUIDWEB_INSTANCE__|$name|g" -e "s|__FLUIDWEB_DOMAIN__|$domain|g" \
      -e "s|__FRONTEND_PORT__|$port|g" "$root/scripts/templates/nginx/fluidweb-production.conf.template"
}

# The instance's saved vhost, with every request answered 503 unless it carries
# the update token. Users cannot write data while an update is verified.
nginx_render_maintenance() {
  local directory="$1" token="$2" rendered page
  [[ "$token" =~ ^[0-9a-f]{32}$ ]] || return 1
  [[ -f "$directory/nginx.conf" && ! -L "$directory/nginx.conf" && -O "$directory/nginx.conf" ]] || return 1
  # Shown to users while an update runs. No double quotes or $ (Nginx string).
  page="<!doctype html><html lang='en'><head><meta charset='utf-8'><meta name='viewport' content='width=device-width, initial-scale=1'><meta http-equiv='refresh' content='30'><title>Application is upgrading</title></head><body style='font-family:system-ui,sans-serif;text-align:center;padding:4em 1em;color:#222'><h1>Application is upgrading</h1><p>FluidWeb is being updated and will be back in a few minutes.</p><p>This page reloads automatically.</p></body></html>"
  rendered="$(awk -v token="$token" -v page="$page" '
    { print }
    /^    location \/ \{$/ && !done {
      print "        default_type text/html;"
      print "        if ($http_x_fluidweb_update_check != \"" token "\") {"
      print "            add_header Retry-After 120 always;"
      print "            add_header Cache-Control no-store always;"
      print "            return 503 \"" page "\";"
      print "        }"
      done = 1
    }
  ' "$directory/nginx.conf")" || return 1
  [[ "$(grep -c 'http_x_fluidweb_update_check' <<< "$rendered")" == 1 ]] || return 1
  printf '%s\n' "$rendered"
}

# Replace the installed vhost of this instance, which must equal $3, with $4.
# nginx -t runs before the reload; on failure the previous file comes back.
nginx_switch_vhost() (
  local name="$1" directory="$2" expected="$3" candidate="$4" binary file="/etc/nginx/conf.d/fluidweb-$1.conf" log="$2/nginx.log"
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ ]] || return 1
  [[ ! -L "$log" && ( ! -e "$log" || ( -f "$log" && -O "$log" ) ) ]] || return 1
  [[ -f "$expected" && ! -L "$expected" && -O "$expected" && -f "$candidate" && ! -L "$candidate" && -O "$candidate" ]] || return 1
  binary="$(host_dependencies_nginx)" || return 1
  [[ -f "$file" && ! -L "$file" && "$(stat -c %u -- "$file")" == 0 ]] && cmp -s -- "$file" "$expected" || {
    echo "Installed Nginx vhost is not the expected one: $file" >&2; return 1;
  }
  if host_dependencies_root install -m 0644 -- "$candidate" "$file" >> "$log" 2>&1 &&
     host_dependencies_root "$binary" -t >> "$log" 2>&1 && nginx_reload >> "$log" 2>&1; then
    return 0
  fi
  host_dependencies_root install -m 0644 -- "$expected" "$file" >> "$log" 2>&1 || :
  host_dependencies_root "$binary" -t >> "$log" 2>&1 && nginx_reload >> "$log" 2>&1 || :
  echo "Nginx validation or reload failed. See $log." >&2
  return 1
)

nginx_reload() {
  if host_dependencies_root /usr/bin/systemctl is-active --quiet nginx; then
    host_dependencies_root /usr/bin/systemctl reload nginx
  else
    host_dependencies_root /usr/bin/systemctl start nginx
  fi
}

nginx_install() (
  umask 077
  local name="$1" directory="$2" root="$3" callback="${4:-}" binary file candidate log previous=0 result mode marker
  [[ "$name" =~ ^[a-z][a-z0-9_-]{1,62}$ ]] || return 1
  mode="$(instance_conf_value "$directory/instance.conf" ENVIRONMENT)" || return 1
  case "$mode" in
    Development) marker="$directory/frontend.ready"; [[ "$(cat "$marker" 2>/dev/null)" == FRONTEND_STATE=ready ]] || return 1 ;;
    Production) marker="$directory/production.ready"; [[ "$(cat "$marker" 2>/dev/null)" == PRODUCTION_STATE=ready ]] || return 1 ;;
    *) return 1 ;;
  esac
  binary="$(host_dependencies_nginx)" || return 1
  file="/etc/nginx/conf.d/fluidweb-$name.conf"
  log="$directory/nginx.log"
  [[ ! -L "$log" && ( ! -e "$log" || ( -f "$log" && -O "$log" ) ) ]] || return 1
  [[ ! -L "$directory/nginx.conf" && ( ! -e "$directory/nginx.conf" || ( -f "$directory/nginx.conf" && -O "$directory/nginx.conf" ) ) ]] || return 1
  candidate="$(mktemp "$directory/nginx-candidate.XXXXXXXX")" || return 1
  trap 'rm -f -- "$candidate"' EXIT
  if [[ "$mode" == Production ]]; then
    nginx_render_production "$name" "$directory" "$root" > "$candidate" || return 1
  else
    nginx_render "$name" "$directory" "$root" > "$candidate" || return 1
  fi
  [[ -d /etc/nginx/conf.d && ! -L /etc/nginx/conf.d ]] || { echo 'Nginx conf.d directory is unavailable.' >&2; return 1; }
  if [[ -e "$file" || -L "$file" ]]; then
    [[ -f "$file" && ! -L "$file" && "$(stat -c %u -- "$file")" == 0 && -f "$directory/nginx.conf" && ! -L "$directory/nginx.conf" && -O "$directory/nginx.conf" ]] &&
      host_dependencies_root cmp -s "$file" "$directory/nginx.conf" || { echo "Existing Nginx vhost is not owned by this instance: $file" >&2; return 1; }
    previous=1
  fi
  if ! host_dependencies_root "$binary" -t > "$log" 2>&1; then
    echo "Existing Nginx configuration is invalid. See $log." >&2; return 1
  fi
  operation_progress "$callback" 1 4
  if ! host_dependencies_root install -m 0644 -- "$candidate" "$file" >> "$log" 2>&1; then
    echo "Cannot install Nginx vhost. See $log." >&2; return 1
  fi
  operation_progress "$callback" 2 4
  result="$(host_dependencies_root "$binary" -t 2>&1)" || result="$result
configuration test failed"
  printf '%s\n' "$result" >> "$log"
  if [[ "$result" == *'configuration test failed'* || "$result" == *'test failed'* || "$result" == *'conflicting server name'* ]] ||
     ! host_dependencies_root "$binary" -t >> "$log" 2>&1 || ! nginx_reload >> "$log" 2>&1; then
    if (( previous )); then
      host_dependencies_root install -m 0644 -- "$directory/nginx.conf" "$file" >> "$log" 2>&1 || true
    else
      host_dependencies_root rm -- "$file" >> "$log" 2>&1 || true
    fi
    host_dependencies_root "$binary" -t >> "$log" 2>&1 && nginx_reload >> "$log" 2>&1 || true
    echo "Nginx validation or reload failed. See $log." >&2; return 1
  fi
  operation_progress "$callback" 3 4
  # Persist the exact installed config for future verified replacements.
  [[ ! -L "$directory/nginx.conf" && ( ! -e "$directory/nginx.conf" || -O "$directory/nginx.conf" ) ]] || return 1
  mv -fT -- "$candidate" "$directory/nginx.conf" || return 1
  operation_progress "$callback" 4 4
)

# Host-network checks use Node's HTTP client with an explicit virtual-host header.
nginx_http_check() {
  local domain="$1" path="$2" kind="$3"
  local -a pull_options=()
  if [[ "${4:-}" == local-only ]]; then pull_options=(--pull never); fi
  docker_install_command "$DOCKER_ACCESS" run --rm "${pull_options[@]}" --network host --user 1000:1000 node:26.15.0-bookworm-slim node -e '
    const http = require("node:http");
    const [host, path, kind] = process.argv.slice(1);
    const req = http.get({hostname:"127.0.0.1",port:80,path,headers:{Host:host},timeout:10000}, res => {
      let body = "";
      res.setEncoding("utf8");
      res.on("data", chunk => { body += chunk; if (body.length > 2000000) req.destroy(); });
      res.on("end", () => {
        try {
          const valid = res.statusCode === 200 && (kind === "angular" ? body.includes("<app-root>") : JSON.parse(body).status === "UP");
          process.exit(valid ? 0 : 1);
        } catch { process.exit(1); }
      });
      res.on("error", () => process.exit(1));
    });
    req.on("timeout", () => req.destroy());
    req.on("error", () => process.exit(1));
  ' "$domain" "$path" "$kind"
}

platform_health_check() (
  local name="$1" directory="$2" root="$3" callback="${4:-}" domain
  domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)" || return 1
  valid_instance_host Development "$domain" || return 1
  nginx_http_check "$domain" / angular >/dev/null 2>&1 || { echo 'Angular page not reachable through host Nginx.' >&2; return 1; }
  operation_progress "$callback" 1 2
  nginx_http_check "$domain" /api/health/ready api >/dev/null 2>&1 || { echo 'Backend readiness not reachable through host Nginx.' >&2; return 1; }
  operation_progress "$callback" 2 2
)

platform_production_health_check() (
  local name="$1" directory="$2" root="$3" callback="${4:-}" domain image
  domain="$(instance_conf_value "$directory/instance.conf" DOMAIN)" || return 1
  image="$(production_saved_image "$directory")" || { echo 'Saved release image of this instance is missing or invalid.' >&2; return 1; }
  nginx_production_http_check "$domain" / angular "$image" || { echo 'Angular page is not reachable through host Nginx.' >&2; return 1; }
  operation_progress "$callback" 1 2
  nginx_production_http_check "$domain" /api/health/ready api "$image" || { echo 'Java/JDBC readiness is not reachable through host Nginx.' >&2; return 1; }
  operation_progress "$callback" 2 2
)

# Reuse the instance's already-pulled release image (from its production.env)
# for host routing checks.
nginx_production_http_check() {
  local domain="$1" path="$2" kind="$3" image="${4:-}" response
  valid_domain "$domain" || return 1
  production_image_valid "$image" || return 1
  case "$path:$kind" in /:angular|/api/health/ready:api) ;; *) return 1 ;; esac
  local -a token=()
  # Set by a Production update while Nginx refuses users.
  if [[ -n "${nginx_check_token:-}" ]]; then token=(-H "X-FluidWeb-Update-Check: $nginx_check_token"); fi
  response="$(docker_install_command "$DOCKER_ACCESS" run --rm --pull never --network host \
    --entrypoint curl "$image" --noproxy '*' -fsS --max-time 10 \
    -H "Host: $domain" "${token[@]}" "http://127.0.0.1$path" 2>/dev/null)" || return 1
  if [[ "$kind" == angular ]]; then [[ "$response" == *'<app-root'* ]];
  else [[ "$response" == '{"status":"UP"}' ]]; fi
}

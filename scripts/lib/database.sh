#!/usr/bin/env bash
# Infrastructure only: no application tables, migrations or admin account.
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/progress.sh"

# Refuse adoption of resources that might belong to another project, including
# stopped containers and orphaned volumes. Exact default names also matter.
database_check_project() {
  local name="$1" kind output row
  for kind in container volume network; do
    case "$kind" in
      container)
        output="$(docker_install_command "$DOCKER_ACCESS" ps -a --filter "label=com.docker.compose.project=$name" --format '{{.Names}}')" || return 1 ;;
      *)
        output="$(docker_install_command "$DOCKER_ACCESS" "$kind" ls --filter "label=com.docker.compose.project=$name" --format '{{.Name}}')" || return 1 ;;
    esac
    if [[ -n "$output" ]]; then
      printf 'Docker project already has %s resources: %s. New installation will not adopt them.\n' "$kind" "$name" >&2
      return 1
    fi
  done
  output="$(docker_install_command "$DOCKER_ACCESS" volume ls --format '{{.Name}}')" || return 1
  while IFS= read -r row; do
    [[ "$row" != "${name}_db-data" ]] || { printf '%s\n' 'Database volume name already exists.' >&2; return 1; }
  done <<< "$output"
  output="$(docker_install_command "$DOCKER_ACCESS" network ls --format '{{.Name}}')" || return 1
  while IFS= read -r row; do
    [[ "$row" != "${name}_default" ]] || { printf '%s\n' 'Docker network name already exists.' >&2; return 1; }
  done <<< "$output"
  output="$(docker_install_command "$DOCKER_ACCESS" ps -a --format '{{.Names}}')" || return 1
  while IFS= read -r row; do
    [[ "$row" != "$name-db-1" ]] || { printf '%s\n' 'Database container name already exists.' >&2; return 1; }
  done <<< "$output"
}

database_compose() (
  local name="$1" directory="$2"
  shift 2
  # Runtime config is explicit; do not inherit an unrelated Compose project.
  local env_file=/dev/null
  [[ ! -f "$directory/.env" ]] || env_file="$directory/.env"
  unset COMPOSE_FILE COMPOSE_PROJECT_NAME COMPOSE_PROFILES COMPOSE_ENV_FILES POSTGRES_IMAGE
  docker_install_command "$DOCKER_ACCESS" compose --project-name "$name" \
    --project-directory "$directory" --env-file "$env_file" -f "$directory/compose.yaml" "$@"
)

# The random hex password travels only on stdin, not in arguments or logs.
database_create_role() {
  database_compose "$1" "$2" exec -T --user postgres db \
      psql -X -q -v ON_ERROR_STOP=1 -U postgres -d postgres >/dev/null 2>&1 <<SQL
BEGIN;
SET LOCAL log_statement = 'none';
SET LOCAL log_min_error_statement = 'panic';
CREATE ROLE fluidweb LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOREPLICATION PASSWORD '$3';
ALTER DATABASE fluidweb OWNER TO fluidweb;
COMMIT;
SQL
}

# Authenticate over TCP rather than trusting pg_isready alone. Verify the
# exact PostgreSQL version, role privileges, ownership and empty app schema.
database_verify_initial() {
  local result verification_sql
  verification_sql="SELECT current_setting('server_version_num') = '180007' AND current_user = 'fluidweb' AND NOT (rolsuper OR rolcreatedb OR rolcreaterole OR rolreplication) AND (SELECT pg_get_userbyid(datdba) = current_user FROM pg_database WHERE datname=current_database()) AND NOT EXISTS (SELECT 1 FROM pg_tables WHERE schemaname = 'public') FROM pg_roles WHERE rolname=current_user;"
  result="$(printf '%s\n' "$3" | database_compose "$1" "$2" exec -T --user postgres db \
      sh -c 'IFS= read -r PGPASSWORD || exit 1; export PGPASSWORD; export PGCONNECT_TIMEOUT=5; exec psql -X -w -At -v ON_ERROR_STOP=1 -h 127.0.0.1 -U fluidweb -d fluidweb -c "$1"' sh "$verification_sql" 2>/dev/null)" || return 1
  [[ "$result" == t ]]
}

database_install() (
  set +x
  set -C
  umask 077
  local name="$1" directory="$2" source_root="$3" password
  local progress_callback="${4:-}" progress_total=4 log="$directory/database.log"
  # Refuse repeat starts here; recovery is a separate lifecycle operation.
  if ! database_check_project "$name"; then return 1; fi
  if [[ -e "$directory/compose.yaml" || -L "$directory/compose.yaml" || -e "$directory/.env" || -L "$directory/.env" ]]; then
    printf '%s\n' 'Runtime Compose configuration already exists.' >&2; return 1
  fi
  if ! printf '%s\n' 'POSTGRES_IMAGE=postgres:18.7-trixie' > "$directory/.env" ||
     ! chmod 600 "$directory/.env" ||
     ! cat "$source_root/compose.yaml" > "$directory/compose.yaml" || ! chmod 600 "$directory/compose.yaml"; then
    printf '%s\n' 'Could not write runtime Compose configuration.' >&2; return 1
  fi
  if ! : > "$log"; then
    printf '%s\n' 'Could not create database log.' >&2; return 1
  fi
  if ! database_compose "$name" "$directory" config --quiet >> "$log" 2>&1; then
    printf 'Database Compose configuration failed. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$progress_callback" 1 "$progress_total"
  if ! database_compose "$name" "$directory" up -d --wait --wait-timeout 180 db >> "$log" 2>&1; then
    printf 'PostgreSQL startup failed. See %s. Runtime files and Docker resources were preserved.\n' "$log" >&2; return 1
  fi
  operation_progress "$progress_callback" 2 "$progress_total"
  # The bootstrap superuser is not the application role. Provision the latter
  # using local peer auth as the postgres OS account.
  if ! IFS= read -r password < "$directory/secrets/database-password" || [[ ! "$password" =~ ^[0-9a-f]{64}$ ]]; then
    printf '%s\n' 'Invalid database application secret.' >&2; return 1
  fi
  if ! database_create_role "$name" "$directory" "$password"; then
    printf '%s\n' 'Database role initialization failed. Sensitive SQL output was suppressed.' >> "$log"
    printf 'Database role initialization failed. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$progress_callback" 3 "$progress_total"
  if ! database_verify_initial "$name" "$directory" "$password"; then
    printf '%s\n' 'Authenticated PostgreSQL verification failed.' >> "$log"
    printf 'Database verification failed. See %s.\n' "$log" >&2; return 1
  fi
  unset password
  if ! printf '%s\n' 'DATABASE_STATE=ready' > "$directory/database.ready"; then
    printf '%s\n' 'Database started but readiness marker could not be written.' >&2; return 1
  fi
  printf '%s\n' 'PostgreSQL 18.7: authenticated connection and empty application schema verified.' >> "$log"
  operation_progress "$progress_callback" 4 "$progress_total"
)

# Resume an unfinished Database stage. Never deletes or recreates the database,
# its volume, secrets or instance.conf. If nothing exists in Docker, only the
# generated Compose files are rewritten; otherwise the verified existing
# database is started and checked, and the role is created only if absent.
database_resume() (
  set +x
  umask 077
  local name="$1" directory="$2" root="$3" callback="${4:-}" ids db backend frontend file password count
  local log="$directory/database.log" unsafe='The existing database could not be verified safely. Nothing was deleted or recreated.'
  [[ ! -e "$directory/database.ready" && ! -L "$directory/database.ready" ]] || return 1
  if ! ids="$(reinstall_check_resources "$name" "$directory" ids)"; then
    printf '%s\n' "$unsafe" >&2; return 1
  fi
  if [[ "$ids" == absent ]]; then
    # No container, volume or network exists: there is no data to preserve.
    for file in compose.yaml .env database.log; do
      file="$directory/$file"
      if [[ -e "$file" || -L "$file" ]]; then
        [[ -f "$file" && ! -L "$file" && -O "$file" ]] || return 1
        rm -- "$file" || return 1
      fi
    done
    database_install "$name" "$directory" "$root" "$callback"
    return
  fi
  IFS='|' read -r db backend frontend <<< "$ids"
  if [[ -n "$backend" || -n "$frontend" || ! -f "$directory/compose.yaml" ]]; then
    printf '%s\n' "$unsafe" >&2; return 1
  fi
  [[ -e "$log" ]] || : > "$log" || return 1
  printf '%s\n' "Resuming database stage: $(date -u +%Y-%m-%dT%H:%M:%SZ)" >> "$log"
  operation_progress "$callback" 1 4
  if ! lifecycle_start_service "$db" Database 180 >> "$log" 2>&1; then
    printf 'Existing PostgreSQL container did not become healthy. Nothing was deleted or recreated. See %s.\n' "$log" >&2; return 1
  fi
  operation_progress "$callback" 2 4
  if ! IFS= read -r password < "$directory/secrets/database-password" || [[ ! "$password" =~ ^[0-9a-f]{64}$ ]]; then
    printf '%s\n' 'Invalid database application secret.' >&2; return 1
  fi
  if ! count="$(database_compose "$name" "$directory" exec -T --user postgres db \
      psql -X -At -v ON_ERROR_STOP=1 -U postgres -d postgres -c "SELECT count(*) FROM pg_roles WHERE rolname = 'fluidweb';" 2>> "$log")"; then
    printf '%s\n' "$unsafe" >&2; return 1
  fi
  case "$count" in
    0)
      if ! database_create_role "$name" "$directory" "$password"; then
        printf '%s\n' 'Database role initialization failed. Sensitive SQL output was suppressed.' >> "$log"
        printf 'Database role initialization failed. See %s.\n' "$log" >&2; return 1
      fi ;;
    1) ;;
    *) printf '%s\n' "$unsafe" >&2; return 1 ;;
  esac
  operation_progress "$callback" 3 4
  if ! database_verify_initial "$name" "$directory" "$password"; then
    printf '%s\n' 'Authenticated PostgreSQL verification failed during resume.' >> "$log"
    printf '%s See %s.\n' "$unsafe" "$log" >&2; return 1
  fi
  unset password
  (set -C; printf '%s\n' 'DATABASE_STATE=ready' > "$directory/database.ready") || return 1
  printf '%s\n' 'PostgreSQL 18.7: existing database verified after resume.' >> "$log"
  operation_progress "$callback" 4 4
)

# Run the production installation controller with deterministic stage boundaries.
(
  source "$SCRIPT_DIR/menus/installation.sh"
  DOCKER_ACCESS=direct
  instance_slot_file() { printf '%s/.%s.path\n' "$fixture" "$1"; }
  instance_slot_path() { printf '%s/%s\n' "$fixture/empty-slots" "$(instance_slot_name "$1")"; }
  host_dependencies_plan() { printf '%s' "${PACKAGE_PLAN:-}"; }
  host_dependencies_validate() { return 0; }
  select_docker_access() { printf '%s\n' "$1" >> "$fixture/approval"; }
  database_check_project() { return 0; }
  instance_slot_register() { printf '%s\n' "$*" >> "$fixture/registered"; }
  stage() {
    printf '%s\n' "$*" >> "$fixture/stages"
    if [[ "${failed_stage:-}" == "$1" ]]; then echo "Failed stage $1"; return 1; fi
  }
  application_prepare() { stage source "$@"; }
  database_install() { stage database "$@"; }
  backend_install() { stage backend "$@"; }
  frontend_install() { stage frontend "$@"; }
  production_install() { stage production "$@"; }
  nginx_install() { stage nginx "$@"; }
  platform_production_health_check() { stage production_health "$@"; }
  platform_health_check() { stage health "$@"; }
  # A separate empty slot per scenario, using real local metadata preparation.
  for failed_stage in none source database backend frontend nginx health; do
    name="team-$failed_stage"
    runtime="$fixture/$name"
    : > "$fixture/approval"
    out="$(installation_prepare Development "$name" "$runtime" 127.0.0.1 8120)"
    [[ "$(cat "$fixture/approval")" == 'runtime preparation and registration and Nginx' ]]
    grep -Fxq "Development $name $runtime" "$fixture/registered"
    if [[ "$failed_stage" == none ]]; then
      assert_contains "$out" 'INSTALLATION COMPLETE'
      for step in database backend frontend nginx health; do
        grep -Fxq "$step $name $runtime $SCRIPT_DIR/.. ui_progress_report" "$fixture/stages"
      done
    else
      assert_contains "$out" "Failed stage $failed_stage"
      assert_contains "$out" '[ FAILED ]'
      assert_absent "$out" 'INSTALLATION COMPLETE'
    fi
  done
  out="$(installation_prepare Production team-prod "$fixture/team-prod" app.example.com 8121)"
  assert_contains "$out" 'ALPHA APPLICATION READY'
  assert_contains "$out" 'http://app.example.com'
  grep -Fxq "production team-prod $fixture/team-prod $SCRIPT_DIR/.. ui_progress_report" "$fixture/stages"
  grep -Fxq "nginx team-prod $fixture/team-prod $SCRIPT_DIR/.. ui_progress_report" "$fixture/stages"
  grep -Fxq "production_health team-prod $fixture/team-prod $SCRIPT_DIR/.. ui_progress_report" "$fixture/stages"
  out="$(failed_stage=production installation_prepare Production team-prod-fail "$fixture/team-prod-fail" app.example.com 8122)"
  assert_contains "$out" 'Failed stage production'
  assert_absent "$out" 'ALPHA APPLICATION READY'
  for failed_stage in nginx production_health; do
    out="$(installation_prepare Production "prod-$failed_stage" "$fixture/prod-$failed_stage" app.example.com 8123)"
    assert_contains "$out" "Failed stage $failed_stage"
    assert_absent "$out" 'ALPHA APPLICATION READY'
  done
  rc=0
  out="$(PACKAGE_PLAN=nginx prepare_host_dependencies Development <<< back)" || rc=$?
  [[ "$rc" == 130 ]]
  assert_contains "$out" 'Installation / Host Dependencies'
  assert_contains "$out" 'Install missing host dependencies'
)

# Redirected input cannot authorize a privileged package installation.
(
  source "$SCRIPT_DIR/menus/installation.sh"
  host_dependencies_plan() { printf '%s\n' nginx; }
  if (( EUID != 0 )); then
    out="$(prepare_host_dependencies Development <<< install)" && exit 1
    assert_contains "$out" 'Installing host packages requires approved sudo access.'
  fi
)

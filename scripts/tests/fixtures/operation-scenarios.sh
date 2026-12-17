# Sourced by menu-preview.sh. Assert exact calls as well as operator feedback.
(
  dev="$fixture/team-dev"
  mkdir -p "$dev/source" "$BACKUP_ROOT/team-dev/$backup_id"
  printf '%s\n' INSTANCE_NAME=team-dev COMPOSE_PROJECT_NAME=team-dev ENVIRONMENT=Development DOMAIN=127.0.0.1 > "$dev/instance.conf"
  record() {
    printf '%s\n' "$*" >> "$fixture/operations"
    if [[ "${FAIL_OPERATION:-}" == "$1" ]]; then echo "Fixture failure in $1"; return 1; fi
  }
  lifecycle_change() { record lifecycle "$@"; }
  uninstall_instance() { record uninstall "$@"; }
  database_reinstall() { record reinstall "$@"; }
  backend_install() { record backend "$@"; }
  frontend_install() { record frontend "$@"; }
  nginx_install() { record nginx "$@"; }
  platform_health_check() { record health "$@"; }
  orphan_reset() { record orphan "$@"; }
  backup_restore() { record restore "$@"; }
  backup_delete() { record delete "$@"; }
  backup_create() { record create "$@"; }
  backup_verify() { record verify "$@"; }
  update_apply() { record update "$@"; }
  logs_stream() { record logs "$@"; }

  for outcome in success failure; do
    run_case() {
      local operation="$1" keys="$2" good="$3" bad="$4" call="$5"
      shift 5
      local rc=0 output FAIL_OPERATION=''
      if [[ "$outcome" == failure ]]; then FAIL_OPERATION="$operation"; fi
      : > "$fixture/operations"
      output="$(screen_case "$outcome / $operation" "$keys" "$@")" || rc=$?
      if [[ "$outcome" == success ]]; then assert_contains "$output" "$good"
      else assert_contains "$output" "$bad"; fi
      if [[ "$operation:$outcome" == update:failure ]]; then [[ "$rc" == 1 ]]; else [[ "$rc" == 0 ]]; fi
      grep -Fxq -- "$call" "$fixture/operations"
    }
    run_case lifecycle $'Development\nstart\nback\nback\n' 'Start completed' 'Fixture failure in lifecycle' \
      "lifecycle Start team-dev $dev Development ui_progress_report" manage_installations
    run_case uninstall $'uninstall\nteam-dev\n' 'Instance removed' 'Fixture failure in uninstall' \
      "uninstall team-dev $dev $ROOT Development team-dev ui_progress_report" uninstall_action team-dev "$dev" Development
    run_case reinstall $'team-dev\n' 'INSTALLATION COMPLETE' 'Fixture failure in reinstall' \
      "reinstall team-dev $dev $ROOT team-dev ui_progress_report" clean_reinstall_action team-dev "$dev" Development
    run_case orphan $'recover\nteam-dev\n' 'Development slot released' 'Recovery failed' \
      "orphan team-dev $dev $ROOT verified team-dev" orphan_recovery_action
    run_case restore "restore"$'\n'"$backup_id"$'\n'"$backup_id"$'\nback\n' 'Restore backup: completed.' 'Restore backup failed.' \
      "restore team-dev $dev Development $ROOT $backup_id $backup_id" instance_backup_action team-dev "$dev" Development
    run_case delete "delete"$'\n'"$backup_id"$'\n'"$backup_id"$'\nback\n' 'Delete backup: completed.' 'Delete backup failed.' \
      "delete team-dev $backup_id $backup_id" instance_backup_action team-dev "$dev" Development
    run_case create $'create\nback\n' 'Create backup: completed.' 'Create backup failed.' \
      "create team-dev $dev Development $ROOT" instance_backup_action team-dev "$dev" Development
    run_case verify "verify"$'\n'"$backup_id"$'\nback\n' 'Verify backup: completed.' 'Verify backup failed.' \
      "verify team-dev $dev Development $backup_id" instance_backup_action team-dev "$dev" Development
    run_case logs $'installation\nnginx\nback\nback\n' 'Last 100 lines' 'Log reading failed' \
      "logs team-dev $dev Development installation nginx recent" instance_logs_action team-dev "$dev" Development
    run_case update $'check\ninstall\nconfirm\nback\n' 'Application update completed' 'Update interrupted or failed' \
      "update team-dev $dev $dev/source $(update_revision) $(update_fetch) metadata" instance_update_action team-dev "$dev" Development
  done
)

(
  # Keep both the host service check and vhost existence check in the fixture.
  health_nginx_config_exists() { return 0; }
  systemctl() { [[ "$*" == 'is-active --quiet nginx' ]]; }
  lifecycle_verified_ids() { printf 'db|backend|frontend\n'; }
  health_backend_http() { return 0; }
  health_frontend_http() { return 0; }
  health_nginx_vhost() { return 0; }
  health_nginx_http() { return 0; }
  out="$(screen_case 'Health / healthy Development stack' $'back\n' instance_health_action fluidweb-dev "$dev" Development)"
  assert_contains "$out" 'Health check: PASSED'
  for label in 'Backend container' 'Frontend container' 'API through Nginx' 'http://127.0.0.1'; do assert_contains "$out" "$label"; done
  # Result and menu stay on the installer screen and fit a 24-line terminal.
  out="$(UI_ALTERNATE=1; printf '\n' | instance_health_action fluidweb-dev "$dev" Development)"
  printf -v leave '\033[?1049l'
  assert_absent "$out" "$leave"
  printf -v clear '\033[2J'
  (( $(wc -l <<< "${out##*"$clear"}") <= 25 ))
  health_backend_http() { [[ "$2" == live ]]; }
  out="$(screen_case 'Health / API without database' $'back\n' instance_health_action fluidweb-dev "$dev" Development)"
  assert_contains "$out" 'Responds, but cannot use the database'
  health_backend_http() { return 0; }
  lifecycle_verified_ids() { return 1; }
  out="$(screen_case 'Health / unverified instance' $'back\n' instance_health_action fluidweb-dev "$dev" Development)"
  assert_contains "$out" 'Health check: FAILED (1 failed'
  lifecycle_verified_ids() { printf 'db|backend|frontend\n'; }
  health_database_query() { return 1; }
  out="$(screen_case 'Health / failed SQL probe' $'back\n' instance_health_action fluidweb-dev "$dev" Development)"
  assert_contains "$out" 'Health check: FAILED'
  assert_contains "$out" 'Connection, login or role check failed'
  health_database_query() { return 0; }
  lifecycle_verified_ids() { printf 'db|application|\n'; }
  health_production_frontend_http() { return 0; }
  nginx_production_http_check() { return 0; }
  out="$(screen_case 'Health / healthy Production HTTP routing' $'back\n' instance_health_action fluidweb-prod "$prod" Production)"
  assert_contains "$out" 'Health check: PASSED'
  assert_contains "$out" 'http://app.example.com'
)

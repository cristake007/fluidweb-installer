#!/usr/bin/env bash
set -Eeuo pipefail
source "$(dirname -- "${BASH_SOURCE[0]}")/fixtures/screen.sh"
out="$(screen_case 'Main menu / exit' $'back\n' main)"
for label in 'Installation & Administration' 'New installation' 'Manage installations' 'System requirements' Exit; do assert_contains "$out" "$label"; done
assert_absent "$out" 'UI PREVIEW'

out="$(screen_case 'Environment / back' $'back\n' new_installation_flow)"
assert_contains "$out" 'Development - editable sources'
assert_contains "$out" 'Production - versioned release'
assert_absent "$out" ' / Configuration'

printf -v input 'development\n\n%s\nlocal\n8090\ninstall\n' "$dev"
out="$(screen_case 'Development / editable runtime and port / review / install' "$input" new_installation_flow)"
for label in 'Runtime directory [' 'Local frontend upstream port [' 'Development / Review' 'http://127.0.0.1' '127.0.0.1:8090'; do assert_contains "$out" "$label"; done
assert_contains "$out" "INSTALL_ARGS:Development|fluidweb-dev|$dev|127.0.0.1|8090"

printf -v input 'development\n\n%s\npublic\n8091\nback\n' "$dev"
out="$(screen_case 'Development / public IPv4 / cancel' "$input" new_installation_flow)"
assert_absent "$out" 'public IPv4'
assert_contains "$out" 'http://8.8.8.8'
assert_absent "$out" INSTALL_ARGS

printf -v input 'production\n\n%s\napp.example.com\n8092\ninstall\n' "$prod"
out="$(screen_case 'Production / editable runtime, domain and port' "$input" new_installation_flow)"
assert_contains "$out" 'Production domain ['
assert_contains "$out" 'Local frontend upstream port ['
assert_contains "$out" 'http://app.example.com'
assert_contains "$out" "INSTALL_ARGS:Production|fluidweb-prod|$prod|app.example.com|8092"
# Review shows only what the operator chose.
for label in 'fluidweb-prod (Production)' '127.0.0.1:8092' 'This address uses HTTP.'; do assert_contains "$out" "$label"; done
for label in PostgreSQL 'Open Liberty' Angular 'Reverse proxy:'; do assert_absent "$out" "$label"; done

printf -v input 'development\n\n%s\nlocal\n80\n\n\nlocal\n8093\nedit\n\n\nlocal\n8094\ninstall\n' "$dev"
out="$(screen_case 'Configuration / invalid port / edit / preserve path' "$input" new_installation_flow)"
assert_contains "$out" 'Enter an upstream port between 1024 and 65535.'
assert_contains "$out" "INSTALL_ARGS:Development|fluidweb-dev|$dev|127.0.0.1|8094"

printf -v input 'development\n\n%s\nlocal\n\nback\n' "$dev"
out="$(BUSY_PORT=8080 screen_case 'Configuration / occupied port fallback' "$input" new_installation_flow)"
assert_contains "$out" 'Local frontend upstream port [8081]'
assert_absent "$out" INSTALL_ARGS
out="$(screen_case 'Configuration / field back' $'development\n:back\n' new_installation_flow)"
assert_absent "$out" 'Development / Review'
assert_absent "$out" INSTALL_ARGS

printf -v input 'development\nteam-dev\n%s/team-dev\npublic\n8095\nedit\n\n\n\n\ninstall\n' "$fixture"
out="$(screen_case 'Custom identity / preserve public access and port through Edit' "$input" new_installation_flow)"
assert_contains "$out" 'Instance name [team-dev]'
assert_contains "$out" "Runtime directory [$fixture/team-dev]"
assert_contains "$out" 'Select action [public]'
assert_contains "$out" "INSTALL_ARGS:Development|team-dev|$fixture/team-dev|8.8.8.8|8095"

printf -v input 'production\nInvalid!\nteam-prod\n%s/team-prod\nbad/domain\n\n\napp.example.com\n8125\n\n\n\n8126\ninstall\n' "$fixture"
out="$(BUSY_PORT=8125 screen_case 'Production / invalid identity, domain and occupied override' "$input" new_installation_flow)"
assert_contains "$out" 'Invalid instance name.'
assert_contains "$out" 'Enter a domain without scheme, path or port.'
assert_contains "$out" 'Upstream port 8125 already has a TCP listener.'
assert_contains "$out" "INSTALL_ARGS:Production|team-prod|$fixture/team-prod|app.example.com|8126"

printf -v input 'development\n\nThe password is shown only once.\n\n%s\nlocal\n8096\ninstall\n' "$dev"
out="$(screen_case 'Configuration / rejected runtime directory is not suggested again' "$input" new_installation_flow)"
[[ "$(grep -Fc "Runtime directory [$dev]" <<< "$out")" == 2 ]]
assert_absent "$out" 'Runtime directory [The password'
assert_contains "$out" "INSTALL_ARGS:Development|fluidweb-dev|$dev|127.0.0.1|8096"

out="$(screen_case 'Manage installations / missing slots' $'back\n' manage_installations)"
assert_contains "$out" 'Manage Installations'
assert_contains "$out" 'Runtime directory absent'
assert_contains "$out" 'Inspect / recover orphan Development'
mkdir "$dev" "$prod"
printf '%s\n' INSTANCE_NAME=fluidweb-dev COMPOSE_PROJECT_NAME=fluidweb-dev ENVIRONMENT=Development DOMAIN=127.0.0.1 > "$dev/instance.conf"
printf '%s\n' INSTANCE_NAME=fluidweb-prod COMPOSE_PROJECT_NAME=fluidweb-prod ENVIRONMENT=Production DOMAIN=app.example.com > "$prod/instance.conf"
out="$(screen_case 'Manage installations / configured / open / back' $'Development\nback\nback\n' manage_installations)"
assert_contains "$out" 'Development (fluidweb-dev)'
assert_contains "$out" 'Production (fluidweb-prod)'
assert_contains "$out" 'Manage FluidWeb'
for label in Start Stop Restart 'View logs' 'Health check' 'Backup & restore' Update 'Clean reinstall' Uninstall Back; do assert_contains "$out" "$label"; done
out="$(screen_case 'Production menu / no Clean reinstall' $'reinstall\nback\n' manage_instance fluidweb-prod Production "$prod")"
assert_absent "$out" 'Clean reinstall'
assert_contains "$out" 'Invalid action.'
assert_contains "$out" Uninstall
out="$(screen_case 'Start / Stop / Restart dispatch' $'start\nstop\nrestart\nback\n' manage_instance fluidweb-dev Development "$dev")"
for action in Start Stop Restart; do assert_contains "$out" "LIFECYCLE:$action|fluidweb-dev|$dev|Development"; done

out="$(screen_case 'View logs / installation and container modes' $'installation\nnginx\nback\ncontainer\nbackend\nrecent\nfrontend\nlive\nback\nback\n' instance_logs_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Installation logs'
assert_contains "$out" 'Container logs'
assert_contains "$out" 'LOGS:installation|nginx|recent'
assert_contains "$out" 'LOGS:container|backend|recent'
assert_contains "$out" 'LOGS:container|frontend|live'

out="$(screen_case 'Health check / production incomplete / refresh' $'refresh\nback\n' instance_health_action fluidweb-prod "$prod" Production)"
assert_contains "$out" 'Health check: INCOMPLETE'
assert_contains "$out" 'Database login'
assert_absent "$out" 'Press Enter to continue'
assert_contains "$out" 'Run checks again'
[[ "$(grep -c 'Health check: INCOMPLETE' <<< "$out")" == 2 ]]

out="$(screen_case 'Backup / list / create / verify / cancel restore and delete' "list"$'\ncreate\nverify\n'"$backup_id"$'\nrestore\n'"$backup_id"$'\nwrong\ndelete\n'"$backup_id"$'\nwrong\nback\n' instance_backup_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Backups: 1'
assert_contains "$out" BACKUP_CREATE_CALLED
assert_contains "$out" "BACKUP_VERIFY:$backup_id"
assert_contains "$out" 'Restore replaces the database'
assert_contains "$out" 'The installed application version is not changed.'
(
  mkdir -p "$BACKUP_ROOT/fluidweb-prod/$backup_id"
  OLD="ghcr.io/cristake007/fluidweb:v1.1-alpha@sha256:$(printf '1%.0s' {1..64})"
  INSTALLED="ghcr.io/cristake007/fluidweb:v1.2-alpha@sha256:$(printf '2%.0s' {1..64})"
  production_saved_image() { printf '%s\n' "$INSTALLED"; }
  printf '%s\n' PURPOSE=pre-update "APPLICATION_RELEASE=$OLD" > "$BACKUP_ROOT/fluidweb-prod/$backup_id/manifest.conf"
  out="$(screen_case 'Restore Production / older version / cancel' "restore"$'\n'"$backup_id"$'\nwrong\nback\n' instance_backup_action fluidweb-prod "$prod" Production)"
  assert_contains "$out" 'Installed version:    v1.2-alpha'
  assert_contains "$out" 'Version in backup:    v1.1-alpha'
  assert_contains "$out" 'The installed application version is not changed.'
  assert_absent "$out" BACKUP_RESTORE:
  out="$(screen_case 'Restore Production / older version / confirm' "restore"$'\n'"$backup_id"$'\n'"$backup_id"$'\nback\n' instance_backup_action fluidweb-prod "$prod" Production)"
  assert_contains "$out" "BACKUP_RESTORE:$backup_id"
)
assert_contains "$out" 'permanently deleted'
assert_absent "$out" BACKUP_RESTORE:
assert_absent "$out" BACKUP_DELETE:

out="$(screen_case 'Update / history / check / changes / cancel' $'history\ncheck\nchanges\ninstall\nback\nback\n' instance_update_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'No updates have been installed yet.'
assert_contains "$out" 'Update available'
assert_contains "$out" CHANGE_FIXTURE
assert_absent "$out" UPDATE_APPLY_CALLED
out="$(screen_case 'Update / check shows both revisions' $'check\nback\n' instance_update_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Target revision:      bbbbbbbbbbbb'
assert_absent "$out" 'Press Enter to continue'
# Install and changes are offered only while an update is available.
out="$(screen_case 'Update / not checked' $'install\nchanges\nback\n' instance_update_action fluidweb-dev "$dev" Development)"
assert_absent "$out" 'Install update'
assert_absent "$out" 'View available changes'
out="$( (update_fetch() { update_revision; }; update_scope() { printf 'current\n'; }
  screen_case 'Update / up to date' $'check\nback\n' instance_update_action fluidweb-dev "$dev" Development) )"
assert_contains "$out" 'Up to date'
assert_absent "$out" 'Install update'
assert_absent "$out" 'View available changes'
out="$( (update_scope() { return 1; }
  screen_case 'Update / unsupported' $'check\nback\n' instance_update_action fluidweb-dev "$dev" Development) )"
assert_contains "$out" 'Unsupported or divergent'
assert_absent "$out" 'Install update'
# History: one row per update, newest first, without raw file content.
(
  v1="ghcr.io/cristake007/fluidweb:v1.1-alpha@sha256:$(printf '1%.0s' {1..64})"
  v2="ghcr.io/cristake007/fluidweb:v1.2-alpha@sha256:$(printf '2%.0s' {1..64})"
  a="$(printf 'a%.0s' {1..40})"; b="$(printf 'b%.0s' {1..40})"; safety=20261217T150846Z-ySi1MMwc
  line() { printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$@"; }
  {
    line 2026-12-17T15:08:44Z STARTED "$v1" "$v2" production none
    line 2026-12-17T15:08:46Z BACKUP_READY "$v1" "$v2" production "$safety"
    line 2026-12-17T15:09:54Z COMPLETED "$v1" "$v2" production "$safety"
    line 2026-12-18T10:00:00Z STARTED "$a" "$b" both none
    line 2026-12-18T10:05:00Z FAILED_RECOVERED "$a" "$b" both "$safety"
    line 2026-12-19T10:00:00Z STARTED "$a" "$b" both none
    line 2026-12-19T10:01:00Z RECOVERY_REQUIRED "$a" "$b" both none
    line 2026-12-20T10:00:00Z STARTED "$a" "$b" both none
    printf 'broken line\n'
  } > "$dev/update-history.tsv"
  out="$(screen_case 'Update / existing history' $'history\nback\n' instance_update_action fluidweb-dev "$dev" Development)"
  out="$(sed $'s/\033\\[[0-9;]*m//g' <<< "$out")"
  expected='Date (UTC)         From           To             Result
2026-12-20 10:00   aaaaaaaaaaaa   bbbbbbbbbbbb   Not finished
2026-12-19 10:00   aaaaaaaaaaaa   bbbbbbbbbbbb   Failed, needs attention
2026-12-18 10:00   aaaaaaaaaaaa   bbbbbbbbbbbb   Failed, previous version restored
  Safety backup: 20261217T150846Z-ySi1MMwc
2026-12-17 15:08   v1.1-alpha     v1.2-alpha     Completed'
  assert_contains "$out" "$expected"
  assert_absent "$out" 'broken line'
  for (( n = 10; n < 25; n++ )); do line "2026-12-$n"T09:00:00Z STARTED "$v1" "$v2" production none; done > "$dev/update-history.tsv"
  out="$(screen_case 'Update / long history' $'history\nback\n' instance_update_action fluidweb-dev "$dev" Development)"
  [[ "$(grep -c 'Not finished' <<< "$out")" == 10 ]]
  assert_contains "$out" '2026-12-24 09:00'
)
rm -- "$dev/update-history.tsv"
out="$( (update_history_file() { return 1; }
  screen_case 'Update / unreadable history' $'history\nback\n' instance_update_action fluidweb-dev "$dev" Development) )"
assert_contains "$out" 'Update history cannot be read'
# Production update: release from the alpha channel, safety backup, rollback.
(
  INSTALLED="ghcr.io/cristake007/fluidweb:v1.1-alpha@sha256:$(printf '1%.0s' {1..64})"
  RELEASE="ghcr.io/cristake007/fluidweb:v1.2-alpha@sha256:$(printf '2%.0s' {1..64})"
  COMPLETE=yes
  production_saved_image() { printf '%s\n' "$INSTALLED"; }
  production_installation_complete() { [[ "$COMPLETE" == yes ]]; }
  production_log_ready() { return 0; }
  production_release_image() { printf '%s\n' "$RELEASE"; }
  production_update_apply() { printf 'PRODUCTION_UPDATE:%s|%s|%s\n' "$@"; }
  out="$(screen_case 'Update Production / history / check / cancel' $'history\ncheck\ninstall\nback\nback\n' instance_update_action fluidweb-prod "$prod" Production)"
  assert_contains "$out" 'No updates have been installed yet.'
  assert_contains "$out" 'Installed release:    v1.1-alpha (sha256:111111111111)'
  assert_contains "$out" 'New release:          v1.2-alpha (sha256:222222222222)'
  assert_contains "$out" 'previous release and data are restored automatically'
  assert_absent "$out" PRODUCTION_UPDATE:
  out="$(screen_case 'Update Production / check / install' $'check\ninstall\nconfirm\nback\n' instance_update_action fluidweb-prod "$prod" Production)"
  assert_contains "$out" "PRODUCTION_UPDATE:fluidweb-prod|$prod|$RELEASE"
  assert_contains "$out" 'Application update completed.'
  # A successful check returns to the page with both versions without a pause.
  out="$(screen_case 'Update Production / check shows both versions' $'check\nback\n' instance_update_action fluidweb-prod "$prod" Production)"
  assert_contains "$out" 'New release:          v1.2-alpha'
  assert_absent "$out" 'Press Enter to continue'
  out="$( (production_release_image() { return 1; }
    screen_case 'Update Production / failed check' $'check\nback\n' instance_update_action fluidweb-prod "$prod" Production) )"
  assert_contains "$out" 'The current release could not be read.'
  assert_contains "$out" 'Press Enter to continue'
  out="$( (production_update_apply() { return 1; }
    screen_case 'Update Production / failed' $'check\ninstall\nconfirm\nback\n' instance_update_action fluidweb-prod "$prod" Production) )"
  assert_contains "$out" 'Update failed. The messages above show the cause and what was restored.'
  out="$( (RELEASE="$INSTALLED"
    screen_case 'Update Production / up to date' $'check\ninstall\nback\n' instance_update_action fluidweb-prod "$prod" Production) )"
  assert_contains "$out" 'Up to date'
  assert_contains "$out" 'Invalid action.'
  assert_absent "$out" 'Install update'
  out="$( (COMPLETE=no
    screen_case 'Update Production / unfinished installation' $'check\nback\n' instance_update_action fluidweb-prod "$prod" Production) )"
  assert_contains "$out" 'Only a completed installation can be updated.'
  assert_absent "$out" 'Update available'
)

out="$(screen_case 'Clean reinstall / wrong confirmation' $'wrong\n' clean_reinstall_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Clean reinstall canceled.'
assert_absent "$out" APPLICATION_PREPARE_CALLED
assert_absent "$out" REINSTALL_CALLED
out="$(screen_case 'Uninstall / wrong confirmation' $'uninstall\nwrong\n' uninstall_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Uninstall canceled.'
assert_absent "$out" UNINSTALL_CALLED
for label in 'Will be permanently deleted:' 'Database, with all its data' 'Will be kept:' "Backups in $BACKUP_ROOT/fluidweb-dev"; do assert_contains "$out" "$label"; done
assert_absent "$out" 'Application source code'
assert_contains "$out" Cancel
for input in $'back\n' $'\n' $'uninstall\n:back\n' $'uninstall\n\n'; do
  out="$(screen_case 'Uninstall / Cancel' "$input" uninstall_action fluidweb-dev "$dev" Development)"
  assert_absent "$out" UNINSTALL_CALLED
done
mkdir "$dev/source"
out="$(screen_case 'Uninstall / source code warning' $'\n' uninstall_action fluidweb-dev "$dev" Development)"
assert_contains "$out" 'Application source code, with any changes made on this server'
rmdir "$dev/source"
out="$(screen_case 'Orphan recovery / cancel' $'back\n' orphan_recovery_action)"
assert_contains "$out" 'Release orphan Development slot'
assert_absent "$out" ORPHAN_RESET_CALLED

out="$(screen_case 'System requirements / refresh' $'check\nback\n' show_requirements)"
for label in 'System Requirements' 'Operating system' CPU 'HTTP port 80' 'Docker CLI' 'Refresh checks'; do assert_contains "$out" "$label"; done
[[ "$(grep -c 'Fixture Linux' <<< "$out")" == 2 ]]
# Facts about the server are one group, separate from the requirements, and
# every title is directly followed by its rows.
out="$(sed $'s/\033\\[[0-9;]*m//g' <<< "$out")"
for pair in $'Required software\n  Docker CLI' $'Ports\n  HTTP port 80' $'System information\n  Operating system'; do assert_contains "$out" "$pair"; done
assert_absent "$out" '[INFO]'

# Validate the actual terminal key decoder using byte sequences.
source "$ROOT/scripts/lib/ui.sh"
[[ "$(printf '\033[A' | ui_read_key)" == up ]]
[[ "$(printf '\033[B' | ui_read_key)" == down ]]
[[ "$(printf '\033OA' | ui_read_key)" == up ]]
[[ "$(printf '\033OB' | ui_read_key)" == down ]]
[[ "$(printf '\033[5~' | ui_read_key)" == pageup ]]
[[ "$(printf '\033[6~' | ui_read_key)" == pagedown ]]
[[ "$(printf '\n' | ui_read_key)" == enter ]]
[[ "$(printf '\033' | ui_read_key)" == back ]]
[[ "$(printf '1' | ui_read_key)" == ignore ]]
# Exercise the interactive selector using actual escape bytes, without a TTY.
source "$ROOT/scripts/lib/log.sh"
selector_output() (
  UI_ALTERNATE=1
  menu_select picked first 'first|First option' 'second|Second option' 'back|Back'
  printf 'SELECTED:%s\n' "$picked"
)
out="$(printf '\033[A\n' | selector_output)"
assert_contains "$out" 'SELECTED:first'
printf -v expected_color '%b%b%s' "$YELLOW" "$UI_BOLD" '> First option'
assert_contains "$out" "$expected_color"
assert_absent "$out" 'Up/Down: Navigate'
out="$(printf '\033[B\033[B\033[B\n' | selector_output)"
assert_contains "$out" 'SELECTED:back'
out="$(printf '\033[B\033[A\033[A\n' | selector_output)"
assert_contains "$out" 'SELECTED:first'
out="$(printf '\033[B\n' | selector_output)"
assert_contains "$out" 'SELECTED:second'
# A blocked move or unrelated key must produce no additional redraw.
initial="$(printf '\n' | selector_output)"
blocked="$(printf '\033[A1\n' | selector_output)"
[[ "$initial" == "$blocked" ]]
at_end="$(printf '\033[B\033[B\n' | selector_output)"
past_end="$(printf '\033[B\033[B\033[B1\n' | selector_output)"
[[ "$at_end" == "$past_end" ]]
# A normal selection change updates two rows, never clears the menu.
out="$(printf '\033[B\n' | selector_output)"
printf -v clear_menu '\033[J'
printf -v clear_line '\033[2K'
assert_absent "$out" "$clear_menu"
assert_absent "$out" "$clear_line"
assert_contains "$out" 'SELECTED:second'
out="$(ui_screen 'New Installation / Environment')"
assert_contains "$out" 'FluidWeb Platform Manager'
assert_contains "$out" 'New Installation / Environment'
assert_absent "$out" 'Installation & Administration'
# Progress is independent of execution and refuses invalid transitions.
progress_output() (
  UI_ALTERNATE=0
  ui_progress_init 'Docker Engine' 'Database'
  if ui_progress_update 0 OK; then exit 1; fi
  ui_progress_update 0 RUNNING
  ui_progress_update 0 OK
  if ui_progress_update 0 RUNNING; then exit 1; fi
  ui_progress_update 1 RUNNING
  ui_progress_update 1 FAILED
  if ui_progress_update 1 OK; then exit 1; fi
  ui_progress_end
)
out="$(progress_output)"
assert_contains "$out" 'Docker Engine'
assert_contains "$out" '[ RUNNING ]'
assert_contains "$out" '[ OK ]'
assert_contains "$out" '[ FAILED ]'
source "$SCRIPT_DIR/tests/fixtures/operation-scenarios.sh"
source "$SCRIPT_DIR/tests/fixtures/install-scenarios.sh"
python3 "$SCRIPT_DIR/tests/terminal.py"
printf '%s\n' 'Menu preview smoke tests passed.'

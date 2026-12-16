#!/usr/bin/env bash
# Update page uses the existing ANSI selector and explicit confirmation.
instance_update_action() {
  local name="$1" directory="$2" environment="$3" root choice current target='' checked='' scope='' status='Not checked' candidate file confirmation rc
  if [[ "$environment" != Development ]]; then
    ui_screen "Manage / $name / Update" ''
    echo_info 'Production updates require a versioned application image and release.'
    pause; return 0
  fi
  if ! root="$(application_source "$directory")"; then
    ui_screen "Manage / $name / Update" ''
    echo_error 'Application checkout missing. Existing monorepo installations require explicit migration or Clean reinstall.'
    pause; return 0
  fi
  while true; do
    ui_screen "Manage / $name / Update" ''
    current="$(update_revision "$root" HEAD 2>/dev/null)" || current=unknown
    if [[ -n "$checked" && "$checked" != "$current" ]]; then
      checked=''; target=''; scope=''; status='Check again (revision changed)'
    fi
    printf '%-21s %s\n' 'Environment:' "$environment" \
      'Current branch:' "$(update_git "$root" symbolic-ref --quiet --short HEAD 2>/dev/null || printf unknown)" \
      'Current revision:' "${current:0:12}" 'Available update:' "$status"
    if [[ -n "$target" && "$target" != "$current" ]]; then
      printf '%-21s %s\n' 'Target revision:' "${target:0:12}" 'Update scope:' "${scope:-Unsupported}"
    fi
    printf '\n'
    menu_select choice check 'check|Check for updates' 'changes|View available changes' \
      'install|Install update' 'history|Update history' 'back|Back' || return 0
    case "$choice" in
      back) return 0 ;;
      check)
        ui_screen "Manage / $name / Check for updates" ''
        checked=''; target=''; scope=''; status='Check failed'
        if candidate="$(update_fetch "$root")"; then
          checked="$current"; target="$candidate"
          if scope="$(update_scope "$root" "$checked" "$target")"; then
            if [[ "$scope" == current ]]; then status='Up to date'
            else status='Update available'; fi
            echo_info "$status"
          else status='Unsupported or divergent'; echo_error "$status"; fi
        else echo_error 'Could not check origin/dev.'; fi
        pause ;;
      changes)
        ui_screen "Manage / $name / View available changes" ''
        if [[ -n "$target" && "$target" != "$current" && "$checked" == "$current" ]]; then
          update_git "$root" log --max-count=30 --format='%h %s' "$current..$target" || :
          printf '\n'
          update_git "$root" diff --stat "$current" "$target" || :
        else echo_info 'Check for updates first. No available changes to display.'; fi
        pause ;;
      history)
        ui_screen "Manage / $name / Update history" ''
        if file="$(update_history_file "$directory")" && [[ -f "$file" ]]; then
          printf '%s\n\n' 'UTC | Status | Previous revision | Target revision | Scope | Backup'
          tail -n 20 -- "$file"
        else echo_info 'No accessible update history.'; fi
        pause ;;
      install)
        ui_screen "Manage / $name / Install update" ''
        if [[ "$checked" != "$current" || -z "$target" || -z "$scope" || "$scope" == current ]]; then
          echo_info 'Check for a supported available update first.'; pause; continue
        fi
        if ! update_worktree_clean "$root" "$scope"; then
          echo_error 'Local changes or unversioned frontend workspace prevent this update.'
          pause; continue
        fi
        printf '%-21s %s\n' 'Current revision:' "$current" 'Target revision:' "$target" 'Scope:' "$scope"
        if [[ "$scope" == metadata ]]; then
          echo_info 'Application documentation only. No application containers will be restarted.'
        else
          echo_info 'A verified safety backup is mandatory. Application services will stop temporarily.'
          echo_info 'Only changed application components will be rebuilt. Database schema upgrades are not supported.'
        fi
        menu_select confirmation back 'confirm|Install update' 'back|Cancel' || return 0
        [[ "$confirmation" == confirm ]] || continue
        if [[ "$scope" != metadata ]]; then
          if ! select_docker_access || ! backup_menu_storage "$name"; then pause; continue; fi
        fi
        set +e
        run_installation_flow update_apply "$name" "$directory" "$root" "$current" "$target" "$scope"
        rc=$?
        set -e
        if (( rc == 0 )); then
          echo_success 'Application update completed.'
          pause
          checked=''; target=''; scope=''; status='Check again'
          continue
        fi
        echo_error 'Update interrupted or failed. Review diagnostics and update history.'
        pause
        # The checkout may have changed even if recovery was incomplete.
        # Exit rather than continuing with a mixture of loaded revisions.
        exit "$rc" ;;
    esac
  done
}

#!/usr/bin/env bash

[[ -n "${__LIB_WORKFLOW_SH:-}" ]] && return 0
__LIB_WORKFLOW_SH=1

: "${WORKFLOW_CHANGED:=0}"
: "${WORKFLOW_ACTIONS:=}"

wf_reset() {
  WORKFLOW_CHANGED=0
  WORKFLOW_ACTIONS=""
}

wf_add_action() {
  local message="$1"

  if [[ -n "${WORKFLOW_CAPTURE_ACTIONS_FILE:-}" ]]; then
    printf '%s\n' "$message" >> "$WORKFLOW_CAPTURE_ACTIONS_FILE"
  fi

  if [[ -z "${WORKFLOW_ACTIONS}" ]]; then
    WORKFLOW_ACTIONS="$message"
  else
    WORKFLOW_ACTIONS+=$'\n'"$message"
  fi
}

wf_mark_changed() {
  WORKFLOW_CHANGED=1
  if [[ -n "${WORKFLOW_CAPTURE_CHANGED_FILE:-}" ]]; then
    printf '1\n' > "$WORKFLOW_CAPTURE_CHANGED_FILE"
  fi
  [[ -n "${1:-}" ]] && wf_add_action "$1"
}

wf_run_install_strict() {
  local install_fn="$1"
  local state_dir actions_file changed_file install_rc line

  state_dir="$(umask 077 && mktemp -d "${TMPDIR:-/tmp}/admin-kit.workflow.XXXXXX")" || {
    echo_error "Could not create temporary workflow state."
    return 1
  }
  actions_file="$state_dir/actions"
  changed_file="$state_dir/changed"
  : > "$actions_file"
  : > "$changed_file"

  local WORKFLOW_CAPTURE_ACTIONS_FILE="$actions_file"
  local WORKFLOW_CAPTURE_CHANGED_FILE="$changed_file"

  (
    set -Eeuo pipefail
    "$install_fn"
  )
  install_rc=$?

  WORKFLOW_CAPTURE_ACTIONS_FILE=""
  WORKFLOW_CAPTURE_CHANGED_FILE=""

  if [[ -s "$changed_file" ]]; then
    WORKFLOW_CHANGED=1
  fi
  while IFS= read -r line || [[ -n "$line" ]]; do
    [[ -n "$line" ]] && wf_add_action "$line"
  done < "$actions_file"

  rm -rf "$state_dir"
  return "$install_rc"
}

wf_default_summary() {
  local name="$1"
  local state="$2"
  echo
  echo_note "Post-install summary (${name})"
  echo_note "State: ${state}"
  if [[ -n "${WORKFLOW_ACTIONS}" ]]; then
    while IFS= read -r line; do
      [[ -n "$line" ]] && echo_note "- $line"
    done <<< "$WORKFLOW_ACTIONS"
  else
    echo_note "- No actions recorded"
  fi
}

run_install_workflow() {
  local name="$1"
  local check_installed_fn="$2"
  local check_conflicts_fn="$3"
  local install_fn="$4"
  local summary_fn="${5:-wf_default_summary}"
  local verify_fn="${6:-$check_installed_fn}"
  local state="no-op"
  local install_rc=0 restore_errexit=0

  wf_reset

  if ! "$check_conflicts_fn"; then
    wf_add_action "Conflict detected"
    "$summary_fn" "$name" "blocked"
    return 1
  fi

  if "$check_installed_fn"; then
    wf_add_action "Already installed/configured"
    "$summary_fn" "$name" "$state"
    return 0
  fi

  [[ $- == *e* ]] && restore_errexit=1
  set +e
  wf_run_install_strict "$install_fn"
  install_rc=$?
  if [[ "$restore_errexit" -eq 1 ]]; then
    set -e
  fi

  if [[ "$install_rc" -ne 0 ]]; then
    wf_add_action "Installation/configuration failed"
    "$summary_fn" "$name" "failed"
    return 1
  fi

  if ! "$verify_fn"; then
    wf_add_action "Post-install verification failed"
    "$summary_fn" "$name" "failed"
    return 1
  fi

  if [[ "${WORKFLOW_CHANGED}" -eq 1 ]]; then
    state="changed"
  fi
  "$summary_fn" "$name" "$state"
  return 0
}

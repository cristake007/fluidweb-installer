#!/usr/bin/env bash
# Shared milestone reporting; operations know completed steps, not UI or percentages.
# The optional observer receives an integer percentage. No timer or background job.
operation_progress() {
  local callback="$1" completed="$2" total="$3"
  [[ -n "$callback" ]] || return 0
  (( total > 0 && completed >= 0 && completed <= total )) || return 2
  "$callback" "$((100 * completed / total))" || :
}

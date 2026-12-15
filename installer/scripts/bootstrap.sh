#!/usr/bin/env bash
set -Eeuo pipefail

__find_project_root() {
  local dir
  dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
  dir="$(dirname -- "$dir")"
  while [[ "$dir" != "/" ]]; do
    if [[ -e "$dir/.project-root" || -d "$dir/.git" ]]; then
      printf '%s\n' "$dir"; return 0
    fi
    dir="$(dirname -- "$dir")"
  done
  return 1
}

if [[ -z "${PROJECT_ROOT:-}" ]]; then
  PROJECT_ROOT="$(__find_project_root)" || {
    echo "ERROR: Could not locate project root (.project-root or .git)!" >&2
    exit 1
  }
  export PROJECT_ROOT
fi

__require_menu_session_for_action() {
  local entry_dir entry_path

  entry_dir="$(cd -- "$(dirname -- "$0")" 2>/dev/null && pwd -P)" || return 0
  entry_path="$entry_dir/$(basename -- "$0")"

  case "$entry_path" in
    "$PROJECT_ROOT"/scripts/*)
      if [[ "${ADMIN_KIT_MENU_SESSION:-}" != "1" ]]; then
        printf 'ERROR: This is an internal admin-kit action.\n' >&2
        printf 'Run it from the repository root with: bash admin_menu.sh\n' >&2
        exit 64
      fi
      ;;
  esac
}

__require_menu_session_for_action
unset -f __require_menu_session_for_action

require() {
  local rel="${1:?relative path required}"
  local path="$PROJECT_ROOT/$rel"
  [[ -r "$path" ]] || { echo "ERROR: Missing or unreadable: $path" >&2; return 1; }
  # shellcheck disable=SC1090
  source "$path"
}

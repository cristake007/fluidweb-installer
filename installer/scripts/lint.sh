#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

if ! command -v shellcheck >/dev/null 2>&1; then
  printf 'ERROR: shellcheck is required. Install it with: apt-get install shellcheck\n' >&2
  exit 1
fi

mapfile -d '' all_files < <(
  find "$ROOT_DIR" -type f -name '*.sh' -not -path "$ROOT_DIR/.git/*" -print0
)

# Dynamic bootstrap paths are validated by the runtime entry tests. Several
# test harnesses intentionally apply redirections to whole command-substitution
# subshells, which ShellCheck reports as SC2188.
shellcheck --severity=warning --exclude=SC1091,SC2188 "${all_files[@]}"

for file in "${all_files[@]}"; do
  bash -n "$file"
done

printf 'Lint passed: ShellCheck and Bash syntax validation for all shell files.\n'

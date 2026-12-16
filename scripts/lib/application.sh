#!/usr/bin/env bash
# The installer and the application have independent Git repositories.
APPLICATION_REPOSITORY=https://github.com/cristake007/fluidweb.git
APPLICATION_BRANCH=dev

application_git() (
  local root="$1"; shift
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
  git -C "$root" --no-pager "$@"
)

application_checkout_valid() {
  local root="$1" remote
  [[ -d "$root" && ! -L "$root" && -O "$root" &&
     "$(realpath -e -- "$root")" == "$root" &&
     -d "$root/.git" && ! -L "$root/.git" && -O "$root/.git" ]] || return 1
  [[ "$(application_git "$root" rev-parse --show-toplevel)" == "$root" &&
     "$(application_git "$root" symbolic-ref --quiet --short HEAD)" == "$APPLICATION_BRANCH" ]] || return 1
  remote="$(application_git "$root" remote get-url origin)" || return 1
  case "$remote" in
    https://github.com/cristake007/fluidweb|https://github.com/cristake007/fluidweb.git|git@github.com:cristake007/fluidweb.git|ssh://git@github.com/cristake007/fluidweb.git) ;;
    *) return 1 ;;
  esac
  application_git "$root" ls-files --error-unmatch backend/pom.xml docker/backend/Dockerfile docker/frontend/Dockerfile >/dev/null
}

application_source() {
  local directory="$1" root="$1/source"
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" &&
     "$(realpath -e -- "$directory")" == "$directory" ]] || return 1
  application_checkout_valid "$root" || {
    echo 'Verified application checkout not found. Expected source/ on branch dev.' >&2; return 1;
  }
  printf '%s\n' "$root"
}

application_prepare() (
  local directory="$1" root="$1/source" callback="${2:-}"
  [[ -d "$directory" && ! -L "$directory" && -O "$directory" &&
     "$(realpath -e -- "$directory")" == "$directory" ]] || return 1
  if [[ -e "$root" || -L "$root" ]]; then
    application_source "$directory" >/dev/null || return 1
  else
    command -v git >/dev/null || { echo 'Git is required for Development.' >&2; return 1; }
    unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES
    umask 022
    # Use the invoking operator's existing Git credentials. Never embed a token.
    GIT_TERMINAL_PROMPT=0 git clone --single-branch --branch "$APPLICATION_BRANCH" -- "$APPLICATION_REPOSITORY" "$root" || {
      echo 'Application clone failed. Configure Git access to the private repository for this user, then retry.' >&2; return 1;
    }
    application_source "$directory" >/dev/null || return 1
  fi
  operation_progress "$callback" 1 1
)

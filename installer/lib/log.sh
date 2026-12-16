#!/usr/bin/env bash

[[ -n "${__LIB_LOG_SH:-}" ]] && return 0
__LIB_LOG_SH=1

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
NC='\033[0m'

_print() { printf "%b%s%b\n" "$2" "$1" "$NC"; }

_log_session() {
  if declare -F ui_session_message >/dev/null; then
    ui_session_message "$1" "$2"
  fi
}

echo_success() { _print "$1" "$GREEN"; _log_session OK "$1"; }
echo_error()   { _print "$1" "$RED"; _log_session FAILED "$1"; }
echo_info() {
  _print "$1" "$YELLOW"
  case "$1" in
    'Press Enter to continue...'|'UI PREVIEW | Sample data only | No system changes') ;;
    *) _log_session INFO "$1" ;;
  esac
}
echo_note()    { _print "$1" "$CYAN"; }

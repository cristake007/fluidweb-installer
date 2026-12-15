#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/workflow.sh"
trap err_trap ERR

PHP_VERSION="8.2"
DEFAULT_VER="8.2"
check_installed(){
  command_exists php \
    && [[ "$(php -r 'printf("%d.%d", PHP_MAJOR_VERSION, PHP_MINOR_VERSION);' 2>/dev/null || true)" == "$PHP_VERSION" ]]
}
check_conflicts(){ [[ "$PHP_VERSION" == "$DEFAULT_VER" ]] && return 0; command_exists extrepo || { echo_error "extrepo is required for PHP ${PHP_VERSION}."; return 1; }; }
install_step(){
  if [[ "$PHP_VERSION" == "$DEFAULT_VER" ]]; then
    apt_update || return 1
    apt_install php php-cli php-common php-mysql php-xml php-curl php-zip php-gd php-mbstring || return 1
  else
    command_exists extrepo || { echo_error "extrepo is required for PHP ${PHP_VERSION}."; return 1; }
    run_as_root extrepo enable sury || return 1
    apt_update || return 1

    if confirm "Install common PHP extensions with PHP ${PHP_VERSION}?"; then
      apt_install "php${PHP_VERSION}" "php${PHP_VERSION}-cli" "php${PHP_VERSION}-common" \
                  "php${PHP_VERSION}-mysql" "php${PHP_VERSION}-xml" "php${PHP_VERSION}-curl" \
                  "php${PHP_VERSION}-zip" "php${PHP_VERSION}-gd" "php${PHP_VERSION}-mbstring" || return 1
    else
      apt_install "php${PHP_VERSION}" || return 1
    fi

    if command -v update-alternatives >/dev/null 2>&1; then
      local php_bin="/usr/bin/php${PHP_VERSION}"
      if [[ -x "$php_bin" ]]; then
        run_as_root update-alternatives --set php "$php_bin" || true
      fi
    fi
  fi
  wf_mark_changed "Installed PHP ${PHP_VERSION}"
}
verify_step(){ check_installed; }
summary_step(){ wf_default_summary "$1" "$2"; php -v | head -n1 || true; }

main(){
  local versions=("$DEFAULT_VER") choice
  local -a menu_entries=()
  need_sudo || exit 1
  echo_info "Install PHP and optionally common extensions."
  command_exists extrepo && versions+=("7.4" "8.1" "8.3" "8.4")
  echo_note "Available PHP versions:"
  for i in "${!versions[@]}"; do
    menu_entries+=("$((i+1))|PHP ${versions[$i]}")
  done
  menu_entries+=("0|Back")
  if ! menu_select choice "Enter your choice" "1" "${menu_entries[@]}"; then
    exit 1
  fi
  [[ "$choice" == "0" ]] && return_to_previous_menu
  [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#versions[@]} )) || { echo_error "Invalid selection."; exit 1; }
  PHP_VERSION="${versions[$((choice-1))]}"
  run_install_workflow "php" check_installed check_conflicts install_step summary_step verify_step
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

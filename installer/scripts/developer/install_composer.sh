#!/usr/bin/env bash
set -Eeuo pipefail
THIS_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
source "$THIS_DIR/../bootstrap.sh"
require "lib/log.sh"; require "lib/ui.sh"; require "lib/core.sh"; require "lib/pkg.sh"; require "lib/workflow.sh"
trap err_trap ERR

METHOD="apt"

composer_healthy() {
  command_exists composer && COMPOSER_ALLOW_SUPERUSER=1 composer --version >/dev/null 2>&1
}

check_installed(){ composer_healthy; }
check_conflicts(){ return 0; }
install_step(){
  if [[ "$METHOD" == "apt" ]]; then
    apt_update || return 1
    if apt_package_installed composer && ! composer_healthy; then
      run_as_root apt-get install --reinstall -y composer php-composer-pcre || return 1
    else
      apt_install composer php-composer-pcre || return 1
    fi
  else
    local expected_signature actual_signature staging_dir installer_file composer_file
    command_exists php || { apt_update || return 1; apt_install php-cli || return 1; }
    command_exists curl || { apt_update || return 1; apt_install curl || return 1; }
    expected_signature="$(curl -fsSL https://composer.github.io/installer.sig)" || return 1
    staging_dir="$(umask 077 && mktemp -d "${TMPDIR:-/tmp}/admin-kit.composer.XXXXXX")" || return 1
    installer_file="$staging_dir/composer-setup.php"
    composer_file="$staging_dir/composer"

    if ! curl -fsSL https://getcomposer.org/installer -o "$installer_file"; then
      rm -rf "$staging_dir"
      return 1
    fi
    actual_signature="$(php -r "echo hash_file('sha384', '$installer_file');")" || {
      rm -rf "$staging_dir"
      return 1
    }
    if [[ "$expected_signature" != "$actual_signature" ]]; then
      rm -rf "$staging_dir"
      echo_error "Invalid installer signature."
      return 1
    fi
    if ! php "$installer_file" --install-dir="$staging_dir" --filename=composer; then
      rm -rf "$staging_dir"
      return 1
    fi
    if ! run_as_root install -m 0755 "$composer_file" /usr/local/bin/composer; then
      rm -rf "$staging_dir"
      return 1
    fi
    rm -rf "$staging_dir"
  fi
  composer_healthy || { echo_error "Composer installation completed but command health check failed."; return 1; }
  wf_mark_changed "Installed Composer via ${METHOD}"
}
verify_step(){ composer_healthy; }
summary_step(){
  wf_default_summary "$1" "$2"
  if composer_healthy; then
    COMPOSER_ALLOW_SUPERUSER=1 composer --version 2>/dev/null | sed '/^Deprecated:/d' || true
  else
    echo_error "Composer command is present but unhealthy."
  fi
}

main(){
  local choice method_label
  need_sudo || exit 1
  echo_info "Install Composer using APT (stable) or official binary (latest)."
  if ! menu_select choice "Enter your choice" "1" \
    "1|APT (stable)" \
    "2|Official binary (latest)" \
    "0|Back"; then
    exit 1
  fi

  case "$choice" in
    1)
      METHOD="apt"
      method_label="APT (stable)"
      ;;
    2)
      METHOD="binary"
      method_label="official binary (latest)"
      ;;
    0|[Qq]) return_to_previous_menu ;;
    *) echo_error "Invalid choice. Enter 1, 2, or 0."; exit 1 ;;
  esac
  menu_confirm "Continue with Composer installation via ${method_label}?"
  if ! run_install_workflow "composer" check_installed check_conflicts install_step summary_step verify_step; then
    exit 1
  fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi

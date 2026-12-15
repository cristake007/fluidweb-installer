#!/usr/bin/env bash

[[ -n "${__LIB_PKG_SH:-}" ]] && return 0
__LIB_PKG_SH=1

readonly APT_GET="apt-get"

# Prevent apt/dpkg from producing terminal progress output containing
# carriage returns, which can corrupt output captured through tee/logging.
APT_OPTIONS=(
  -o Dpkg::Use-Pty=0
  -o APT::Color=0
)

ensure_apt_supported() {
  if ! command -v "$APT_GET" >/dev/null 2>&1; then
    echo_error "apt-get not found. This admin-kit currently supports Debian/Ubuntu systems only."
    return 1
  fi
}

apt_update() {
  ensure_apt_supported || return 1

  run_as_root env DEBIAN_FRONTEND=noninteractive \
    "$APT_GET" "${APT_OPTIONS[@]}" update 2>&1
}

apt_upgrade() {
  ensure_apt_supported || return 1

  run_as_root env DEBIAN_FRONTEND=noninteractive \
    "$APT_GET" "${APT_OPTIONS[@]}" \
    -o Dpkg::Options::="--force-confdef" \
    -o Dpkg::Options::="--force-confold" \
    dist-upgrade -y 2>&1
}

apt_install() {
  ensure_apt_supported || return 1

  if (( $# == 0 )); then
    echo_error "apt_install: no packages specified."
    return 1
  fi

  run_as_root env DEBIAN_FRONTEND=noninteractive \
    "$APT_GET" "${APT_OPTIONS[@]}" install -y "$@" 2>&1
}

apt_remove() {
  ensure_apt_supported || return 1

  if (( $# == 0 )); then
    echo_error "apt_remove: no packages specified."
    return 1
  fi

  run_as_root env DEBIAN_FRONTEND=noninteractive \
    "$APT_GET" "${APT_OPTIONS[@]}" remove -y "$@" 2>&1
}

install_items() {
  local kind="${1:-package}"
  shift || true

  if (( $# == 0 )); then
    echo_error "No ${kind}s specified."
    return 1
  fi

  apt_update || return 1
  apt_install "$@"
}

# Strict Debian package-state check.
apt_package_installed() {
  ensure_apt_supported || return 1

  local package_name="${1:-}"

  if [[ -z "$package_name" ]]; then
    echo_error "apt_package_installed: package name is required."
    return 1
  fi

  dpkg-query -W -f='${db:Status-Status}\n' \
    "$package_name" 2>/dev/null |
    grep -qx 'installed'
}

# Broad installed-item check using supported installation paths.
item_is_installed() {
  local name="${1:-}"

  if [[ -z "$name" ]]; then
    echo_error "item_is_installed: item name is required."
    return 1
  fi

  if apt_package_installed "$name"; then
    return 0
  fi

  if command -v "$name" >/dev/null 2>&1; then
    return 0
  fi

  if [[ -x "/usr/local/bin/$name" ]]; then
    return 0
  fi

  if systemctl list-unit-files --type=service --no-legend 2>/dev/null |
      awk '{print $1}' |
      grep -Fqx "${name}.service"; then
    return 0
  fi

  if command -v snap >/dev/null 2>&1 &&
      snap list 2>/dev/null |
      awk 'NR > 1 {print $1}' |
      grep -Fqx "$name"; then
    return 0
  fi

  if command -v flatpak >/dev/null 2>&1 &&
      flatpak list 2>/dev/null |
      awk -F '\t' '{print $1}' |
      grep -Fqx "$name"; then
    return 0
  fi

  return 1
}

add_mysql_repo() {
  local list_file="/etc/apt/sources.list.d/mysql.list"
  local keyring_file="/usr/share/keyrings/mysql-apt.gpg"
  local codename

  codename="$(
    . /etc/os-release
    printf '%s' "${VERSION_CODENAME:-}"
  )"

  if [[ -z "$codename" ]]; then
    echo_error "Could not detect Debian codename."
    return 1
  fi

  echo_note "Adding Oracle MySQL APT repository (8.4 LTS)..."

  curl -fsSL https://repo.mysql.com/RPM-GPG-KEY-mysql-2023 |
    run_as_root gpg --dearmor --yes -o "$keyring_file" ||
    return 1

  printf '%s\n' \
    "deb [signed-by=$keyring_file] http://repo.mysql.com/apt/debian/ ${codename} mysql-8.4-lts mysql-tools" |
    run_as_root tee "$list_file" >/dev/null
}
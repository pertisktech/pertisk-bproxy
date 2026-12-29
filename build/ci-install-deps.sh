#!/usr/bin/env bash
# Install packages required to test and build pertisk-bproxy on a Linux runner.
# Supports Debian/Ubuntu (apt) and RHEL/AlmaLinux/Rocky (dnf/yum).
set -euo pipefail

BLOOD_VERSION="${BLOOD_VERSION:-0.0.26}"

have_blood() {
  command -v blood >/dev/null 2>&1 || [ -x "${HOME}/.blood/bin/blood" ]
}

deps_ok() {
  command -v clang >/dev/null 2>&1 \
    && command -v git >/dev/null 2>&1 \
    && command -v curl >/dev/null 2>&1 \
    && have_blood
}

install_blood() {
  if have_blood; then
    export PATH="${HOME}/.blood/bin:${PATH}"
    blood --version
    return 0
  fi
  curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version "$BLOOD_VERSION"
  export PATH="${HOME}/.blood/bin:${PATH}"
  blood --version
}

if [ "${CI_SKIP_NATIVE_DEPS:-0}" = "1" ]; then
  echo "CI_SKIP_NATIVE_DEPS=1 — skipping native dependency install"
  exit 1
fi

if deps_ok; then
  export PATH="${HOME}/.blood/bin:${PATH}"
  echo "native Blood build deps already present"
  exit 0
fi

if command -v apt-get >/dev/null 2>&1; then
  if command -v sudo >/dev/null 2>&1; then
    sudo apt-get update
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates clang curl git lld apache2-utils openssl pkg-config
  else
    apt-get update
    DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
      ca-certificates clang curl git lld apache2-utils openssl pkg-config
  fi
elif command -v dnf >/dev/null 2>&1; then
  if command -v sudo >/dev/null 2>&1; then
    sudo dnf install -y clang lld git curl ca-certificates openssl httpd-tools pkgconf-pkg-config
  else
    dnf install -y clang lld git curl ca-certificates openssl httpd-tools pkgconf-pkg-config
  fi
else
  echo "no apt-get or dnf; cannot install native deps" >&2
  exit 1
fi

install_blood
deps_ok

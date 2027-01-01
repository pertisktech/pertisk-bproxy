#!/usr/bin/env bash
# Install packages required to test and build pertisk-bproxy on a Linux runner.
# Supports Debian/Ubuntu (apt) and RHEL/AlmaLinux/Rocky (dnf/yum).
# Blood pkg/quic compiles quic_shim.c against ngtcp2 and OpenSSL in /usr/local.
set -euo pipefail

BLOOD_VERSION="${BLOOD_VERSION:-0.0.30}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

have_blood() {
  command -v blood >/dev/null 2>&1 || [ -x "${HOME}/.blood/bin/blood" ]
}

openssl_ok() {
  local ver
  ver="$(openssl version 2>/dev/null | awk '{print $2}')"
  case "$ver" in
    3.[5-9]*|3.[1-9][0-9]*|[4-9].*) return 0 ;;
    *) return 1 ;;
  esac
}

ngtcp2_ok() {
  [ -f /usr/local/include/ngtcp2/ngtcp2.h ] \
    && [ -f /usr/local/include/ngtcp2/ngtcp2_crypto_ossl.h ] \
    && { [ -e /usr/local/lib/libngtcp2.so ] || [ -e /usr/local/lib/libngtcp2.a ]; } \
    && { [ -e /usr/local/lib/libngtcp2_crypto_ossl.so ] || [ -e /usr/local/lib/libngtcp2_crypto_ossl.a ]; }
}

headers_ok() {
  [ -f /usr/include/openssl/ssl.h ] || [ -f /usr/local/include/openssl/ssl.h ]
}

deps_ok() {
  command -v clang >/dev/null 2>&1 \
    && command -v git >/dev/null 2>&1 \
    && command -v curl >/dev/null 2>&1 \
    && have_blood \
    && openssl_ok \
    && headers_ok \
    && ngtcp2_ok
}

install_blood() {
  export PATH="${HOME}/.blood/bin:${PATH}"
  if have_blood; then
    if blood toolchain list | grep -Eq "(^|[[:space:]*])${BLOOD_VERSION}([[:space:]]|$)"; then
      blood --version
      return 0
    fi
    blood toolchain install "$BLOOD_VERSION"
    blood --version
    return 0
  fi
  curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version "$BLOOD_VERSION"
  blood --version
}

install_h3() {
  if ngtcp2_ok && openssl_ok && headers_ok; then
    echo "ngtcp2 and OpenSSL headers already present"
    return 0
  fi
  chmod +x "$ROOT/scripts/install-h3-libs.sh"
  bash "$ROOT/scripts/install-h3-libs.sh"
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

as_root() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1 && sudo -n true 2>/dev/null; then
    sudo -n "$@"
  else
    echo "need root or passwordless sudo to install packages" >&2
    return 1
  fi
}

if command -v apt-get >/dev/null 2>&1; then
  as_root apt-get update
  as_root env DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    build-essential ca-certificates clang cmake curl git libc6-dev libssl-dev lld \
    apache2-utils openssl pkg-config python3
elif command -v dnf >/dev/null 2>&1; then
  as_root dnf install -y \
    clang lld git curl ca-certificates openssl openssl-devel pkgconf-pkg-config \
    cmake gcc gcc-c++ make httpd-tools python3
else
  echo "no apt-get or dnf; cannot install native deps" >&2
  exit 1
fi

install_blood
install_h3
if command -v ldconfig >/dev/null 2>&1; then
  as_root ldconfig /usr/local/lib || as_root ldconfig || true
fi
deps_ok

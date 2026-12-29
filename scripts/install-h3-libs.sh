#!/usr/bin/env bash
# Build ngtcp2 with the OpenSSL crypto backend into PREFIX (default /usr/local).
# Blood HTTP/3 needs ngtcp2 1.23+ and OpenSSL 3.5+. Distro packages are often older.
set -euo pipefail

PREFIX="${PREFIX:-/usr/local}"
NGTCP2_VERSION="${NGTCP2_VERSION:-1.27.1}"
WORKDIR="${WORKDIR:-$(mktemp -d)}"
JOBS="${JOBS:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 2)}"

need_openssl() {
  local ver
  ver="$(openssl version 2>/dev/null | awk '{print $2}')"
  case "$ver" in
    3.[5-9]*|3.[1-9][0-9]*|[4-9].*) return 0 ;;
    *)
      echo "OpenSSL 3.5+ is required for Blood HTTP/3 (found: ${ver:-none})" >&2
      return 1
      ;;
  esac
}

need_openssl
command -v cmake >/dev/null
command -v pkg-config >/dev/null
command -v curl >/dev/null

mkdir -p "$WORKDIR"
cd "$WORKDIR"
if [ ! -f "ngtcp2-${NGTCP2_VERSION}.tar.gz" ]; then
  curl -fsSL -o "ngtcp2-${NGTCP2_VERSION}.tar.gz" \
    "https://github.com/ngtcp2/ngtcp2/releases/download/v${NGTCP2_VERSION}/ngtcp2-${NGTCP2_VERSION}.tar.gz"
fi
if ! tar -xzf "ngtcp2-${NGTCP2_VERSION}.tar.gz"; then
  echo "tar extract failed; retrying with python3"
  command -v python3 >/dev/null
  python3 -c "import tarfile; tarfile.open('ngtcp2-${NGTCP2_VERSION}.tar.gz').extractall('.')"
fi
test -d "ngtcp2-${NGTCP2_VERSION}"
cmake -S "ngtcp2-${NGTCP2_VERSION}" -B build \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DENABLE_OPENSSL=ON \
  -DENABLE_GNUTLS=OFF \
  -DENABLE_WOLFSSL=OFF \
  -DBUILD_TESTING=OFF
cmake --build build -j "$JOBS"
cmake --install build
if command -v ldconfig >/dev/null 2>&1; then
  ldconfig "$PREFIX/lib" || ldconfig || true
fi
echo "installed ngtcp2 ${NGTCP2_VERSION} into ${PREFIX}"

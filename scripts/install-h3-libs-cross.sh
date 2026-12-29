#!/usr/bin/env bash
# Cross-build ngtcp2 for TARGETARCH (amd64|arm64) into PREFIX (default /usr/local).
# Run inside a native-arch Ubuntu container with the matching GNU cross compiler
# and libssl-dev:$TARGETARCH already installed.
set -euo pipefail

TARGETARCH="${TARGETARCH:?TARGETARCH is required (amd64 or arm64)}"
PREFIX="${PREFIX:-/usr/local}"
NGTCP2_VERSION="${NGTCP2_VERSION:-1.27.1}"
WORKDIR="${WORKDIR:-$(mktemp -d)}"
JOBS="${JOBS:-$(nproc 2>/dev/null || echo 2)}"

case "$TARGETARCH" in
  amd64)
    GNU_TRIPLET=x86_64-linux-gnu
    CMAKE_SYSTEM_PROCESSOR=x86_64
    ;;
  arm64)
    GNU_TRIPLET=aarch64-linux-gnu
    CMAKE_SYSTEM_PROCESSOR=aarch64
    ;;
  *)
    echo "unsupported TARGETARCH: $TARGETARCH" >&2
    exit 1
    ;;
esac

CC="${GNU_TRIPLET}-gcc"
command -v "$CC" >/dev/null
command -v cmake >/dev/null
command -v curl >/dev/null
test -f "/usr/lib/${GNU_TRIPLET}/libssl.so"
test -f /usr/include/openssl/ssl.h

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
  -DCMAKE_SYSTEM_NAME=Linux \
  -DCMAKE_SYSTEM_PROCESSOR="$CMAKE_SYSTEM_PROCESSOR" \
  -DCMAKE_C_COMPILER="$CC" \
  -DCMAKE_INSTALL_LIBDIR=lib \
  -DOPENSSL_INCLUDE_DIR=/usr/include \
  -DOPENSSL_SSL_LIBRARY="/usr/lib/${GNU_TRIPLET}/libssl.so" \
  -DOPENSSL_CRYPTO_LIBRARY="/usr/lib/${GNU_TRIPLET}/libcrypto.so" \
  -DENABLE_OPENSSL=ON \
  -DENABLE_GNUTLS=OFF \
  -DENABLE_WOLFSSL=OFF \
  -DBUILD_TESTING=OFF
cmake --build build -j "$JOBS"
cmake --install build

# Blood FFI allows /usr/local/include. Multiarch headers live under
# /usr/${GNU_TRIPLET}/include and are otherwise refused as outside the package root.
mkdir -p "$PREFIX/include" "$PREFIX/lib"
cp -a "/usr/${GNU_TRIPLET}/include/." "$PREFIX/include/"
if [ -d "/usr/lib/${GNU_TRIPLET}" ]; then
  cp -a /usr/lib/${GNU_TRIPLET}/libssl.so* "$PREFIX/lib/" || true
  cp -a /usr/lib/${GNU_TRIPLET}/libcrypto.so* "$PREFIX/lib/" || true
fi
echo "installed cross ngtcp2 ${NGTCP2_VERSION} for ${TARGETARCH} into ${PREFIX}"

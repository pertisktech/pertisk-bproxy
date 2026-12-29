#!/usr/bin/env bash
# Release-build Blood proxy and ingress binaries with --opt 3.
#
# Usage (repo root):
#   ./scripts/release-build.sh
#   ARCHES="amd64 arm64" ./scripts/release-build.sh
#
# On Linux the native arch is built with the host toolchain. Other arches, and
# all Linux builds from macOS, use Docker. Older x86-64 VPS CPUs need
# BLOOD_CPU=generic.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OPT="${BLOOD_OPT:-3}"
BLOOD_CPU="${BLOOD_CPU:-}"
BLOOD_VERSION="${BLOOD_VERSION:-0.0.26}"
OUT_ROOT="${OUT_ROOT:-$ROOT/release}"
BUILDER_IMAGE="${BUILDER_IMAGE:-ubuntu:26.04}"

host_arch() {
  case "$(uname -m)" in
    x86_64|amd64) echo amd64 ;;
    aarch64|arm64) echo arm64 ;;
    *) echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
  esac
}

HOST_OS="$(uname -s)"
HOST_ARCH="$(host_arch)"
if [ -z "${ARCHES:-}" ]; then
  ARCHES="$HOST_ARCH"
fi

ensure_admin_dist() {
  if [ -f admin/dist/index.html ]; then
    return
  fi
  echo "==> Building admin/dist"
  (cd admin && pnpm install && pnpm build)
  test -f admin/dist/index.html
}

build_native() {
  local arch="$1"
  local dest="$OUT_ROOT/linux-$arch"
  mkdir -p "$dest"
  if ! command -v blood >/dev/null 2>&1; then
    echo "blood is required to build Linux binaries" >&2
    exit 1
  fi
  echo "==> Native Linux release build ($arch, --opt $OPT)"
  if [ -n "$BLOOD_CPU" ]; then
    export BLOOD_CPU
  fi
  blood build bproxy.main --release --opt "$OPT" -o "$dest/pertisk-bproxy"
  blood build bingress.main --release --opt "$OPT" -o "$dest/pertisk-ingress"
  chmod 0755 "$dest/pertisk-bproxy" "$dest/pertisk-ingress"
  file "$dest/pertisk-bproxy" "$dest/pertisk-ingress" || true
}

build_docker() {
  local arch="$1"
  local dest="$OUT_ROOT/linux-$arch"
  local platform="linux/$arch"
  mkdir -p "$dest"
  echo "==> Docker release build ($platform, --opt $OPT)"
  docker build \
    --platform "$platform" \
    -f docker/Dockerfile.release \
    --build-arg "BLOOD_VERSION=$BLOOD_VERSION" \
    --build-arg "BLOOD_OPT=$OPT" \
    --build-arg "BLOOD_CPU=$BLOOD_CPU" \
    --target artifacts \
    -o "type=local,dest=$dest" \
    "$ROOT"
  chmod 0755 "$dest/pertisk-bproxy" "$dest/pertisk-ingress"
  ls -l "$dest/pertisk-bproxy" "$dest/pertisk-ingress"
}

ensure_admin_dist

for arch in $ARCHES; do
  case "$arch" in
    amd64|arm64) ;;
    *) echo "ARCHES entries must be amd64 or arm64 (got $arch)" >&2; exit 1 ;;
  esac
  if [ "$HOST_OS" = Linux ] && [ "$HOST_ARCH" = "$arch" ] && [ "${FORCE_DOCKER:-0}" != 1 ]; then
    build_native "$arch"
  else
    build_docker "$arch"
  fi
done

echo "==> Release artifacts"
find "$OUT_ROOT" -maxdepth 2 -type f \( -name pertisk-bproxy -o -name pertisk-ingress \) | sort

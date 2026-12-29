#!/usr/bin/env bash
# Build a Linux RPM for pertisk-b-proxy. Run from the repo root on the target arch.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="${VERSION:-0.1.0}"
RELEASE_DIR="${RELEASE_DIR:-$ROOT/release}"
TOPDIR="${TOPDIR:-$ROOT/.rpmbuild}"
BIN_SRC="${BIN_SRC:-}"

if [ -z "$BIN_SRC" ]; then
  if ! command -v blood >/dev/null 2>&1; then
    echo "blood is required to build the binary" >&2
    exit 1
  fi
  blood build bproxy.main --release -o "$ROOT/bproxy-linux"
  BIN_SRC="$ROOT/bproxy-linux"
fi

if [ ! -x "$BIN_SRC" ]; then
  echo "missing binary: $BIN_SRC" >&2
  exit 1
fi

if [ ! -f admin/dist/index.html ]; then
  echo "admin/dist missing; run: (cd admin && pnpm install && pnpm build)" >&2
  exit 1
fi

rm -rf "$TOPDIR"
mkdir -p "$TOPDIR"/{BUILD,RPMS,SOURCES,SPECS,SRPMS} "$RELEASE_DIR"
install -m 0755 "$BIN_SRC" "$TOPDIR/SOURCES/pertisk-b-proxy"
install -m 0644 build/rpm/pertisk-b-proxy.service "$TOPDIR/SOURCES/pertisk-b-proxy.service"
install -m 0644 build/rpm/pertisk-b-proxy.conf "$TOPDIR/SOURCES/pertisk-b-proxy.conf"
cp -a admin/dist "$TOPDIR/SOURCES/admin-dist"
install -m 0644 build/rpm/pertisk-b-proxy.spec "$TOPDIR/SPECS/pertisk-b-proxy.spec"

rpmbuild -bb \
  --define "_topdir $TOPDIR" \
  --define "version $VERSION" \
  --define "_arch $(uname -m)" \
  "$TOPDIR/SPECS/pertisk-b-proxy.spec"

find "$TOPDIR/RPMS" -name 'pertisk-b-proxy-*.rpm' -exec cp -f {} "$RELEASE_DIR/" \;
ls -l "$RELEASE_DIR"/pertisk-b-proxy-*.rpm

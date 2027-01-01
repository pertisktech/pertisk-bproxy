#!/usr/bin/env bash
# Build a Linux RPM for pertisk-bproxy. Run from the repo root on the target arch.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

VERSION="${VERSION:-0.1.0}"
RELEASE_DIR="${RELEASE_DIR:-$ROOT/release}"
TOPDIR="${TOPDIR:-${RUNNER_TEMP:-${TMPDIR:-/tmp}}/pertisk-bproxy-rpmbuild}"
BIN_SRC="${BIN_SRC:-}"
RPM_TARGET="${RPM_TARGET:-$(uname -m)}"

if [ -z "$BIN_SRC" ]; then
  if ! command -v blood >/dev/null 2>&1; then
    echo "blood is required to build the binary" >&2
    exit 1
  fi
  BLOOD_PIN="$(sed -n 's/.*toolchain: "\([0-9.]*\)".*/\1/p' workspace.blood | head -n1)"
  if [ -n "$BLOOD_PIN" ]; then
    export BLOOD_TOOLCHAIN="$BLOOD_PIN"
  fi
  blood build bproxy.main --release --opt "${BLOOD_OPT:-3}" -o "$ROOT/bproxy-linux"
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
install -m 0755 "$BIN_SRC" "$TOPDIR/SOURCES/pertisk-bproxy"
install -m 0644 build/rpm/pertisk-bproxy.service "$TOPDIR/SOURCES/pertisk-bproxy.service"
install -m 0644 build/rpm/pertisk-bproxy.conf "$TOPDIR/SOURCES/pertisk-bproxy.conf"
install -m 0644 build/rpm/99-pertisk-bproxy.conf "$TOPDIR/SOURCES/99-pertisk-bproxy.conf"
# Stamp the RPM version into the unit. The conf file is noreplace, and systemd
# EnvironmentFile overrides Environment=, so %post also rewrites PERTISK_VERSION.
sed -i "s/^Environment=PERTISK_VERSION=.*/Environment=PERTISK_VERSION=${VERSION}/" "$TOPDIR/SOURCES/pertisk-bproxy.service"
if grep -q '^PERTISK_VERSION=' "$TOPDIR/SOURCES/pertisk-bproxy.conf"; then
  sed -i "s/^PERTISK_VERSION=.*/PERTISK_VERSION=${VERSION}/" "$TOPDIR/SOURCES/pertisk-bproxy.conf"
else
  printf '\nPERTISK_VERSION=%s\n' "$VERSION" >> "$TOPDIR/SOURCES/pertisk-bproxy.conf"
fi
cp -a admin/dist "$TOPDIR/SOURCES/admin-dist"
install -m 0644 build/rpm/pertisk-bproxy.spec "$TOPDIR/SPECS/pertisk-bproxy.spec"

rpmbuild -bb \
  --target "$RPM_TARGET" \
  --define "_topdir $TOPDIR" \
  --define "version $VERSION" \
  --define "_arch $RPM_TARGET" \
  "$TOPDIR/SPECS/pertisk-bproxy.spec"

find "$RELEASE_DIR" -name "pertisk-bproxy-${VERSION}-*.${RPM_TARGET}.rpm" -delete
find "$TOPDIR/RPMS" -name "pertisk-bproxy-${VERSION}-*.rpm" -exec cp -f {} "$RELEASE_DIR/" \;
ls -l "$RELEASE_DIR"/pertisk-bproxy-"${VERSION}"-*.rpm

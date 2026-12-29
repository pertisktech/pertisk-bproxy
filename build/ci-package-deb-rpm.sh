#!/usr/bin/env bash
# Build pertisk-bproxy DEB and RPM for one architecture.
set -euo pipefail

: "${VERSION:?VERSION required}"
: "${deb_arch:?deb_arch required}"
: "${rpm_arch:?rpm_arch required}"
: "${BIN_SRC:?BIN_SRC required}"

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
OUTPUT_DIR="${OUTPUT_DIR:-$ROOT/release}"
mkdir -p "$OUTPUT_DIR"

if [ ! -x "$BIN_SRC" ]; then
  echo "missing binary: $BIN_SRC" >&2
  exit 1
fi
if [ ! -f admin/dist/index.html ]; then
  echo "admin/dist missing" >&2
  exit 1
fi

host_arch() {
  case "$(uname -m)" in
    x86_64|amd64) echo amd64 ;;
    aarch64|arm64) echo arm64 ;;
    *) echo unknown ;;
  esac
}

build_rpm() {
  if command -v rpmbuild >/dev/null 2>&1 && [ "$(host_arch)" = "$deb_arch" ]; then
    BIN_SRC="$BIN_SRC" VERSION="$VERSION" ./scripts/build-rpm.sh
    return
  fi
  if ! command -v docker >/dev/null 2>&1; then
    echo "rpmbuild unavailable and docker missing" >&2
    exit 1
  fi
  docker run --rm \
    -v "$ROOT:/src" -w /src \
    almalinux:10 bash -lc "
      set -euo pipefail
      dnf install -y rpm-build >/tmp/dnf.log
      BIN_SRC='$BIN_SRC' VERSION='$VERSION' RPM_TARGET='${rpm_arch}' ./scripts/build-rpm.sh
    "
  docker run --rm -v "$ROOT:/src" alpine:3.20 \
    chown -R "$(id -u):$(id -g)" /src/release /src/admin 2>/dev/null || true
}

build_deb() {
  local stage
  stage="$(mktemp -d)"
  mkdir -p "$stage/DEBIAN" \
    "$stage/usr/bin" \
    "$stage/usr/share/pertisk-bproxy/admin" \
    "$stage/etc/pertisk-bproxy" \
    "$stage/lib/systemd/system" \
    "$stage/etc/sysctl.d" \
    "$stage/var/lib/pertisk-bproxy" \
    "$stage/var/log/pertisk-bproxy"
  install -m 0755 "$BIN_SRC" "$stage/usr/bin/pertisk-bproxy"
  cp -a admin/dist "$stage/usr/share/pertisk-bproxy/admin/dist"
  install -m 0644 build/rpm/pertisk-bproxy.conf "$stage/etc/pertisk-bproxy/pertisk-bproxy.conf"
  install -m 0644 build/rpm/pertisk-bproxy.service "$stage/lib/systemd/system/pertisk-bproxy.service"
  install -m 0644 build/rpm/99-pertisk-bproxy.conf "$stage/etc/sysctl.d/99-pertisk-bproxy.conf"
  cat > "$stage/DEBIAN/control" <<EOF
Package: pertisk-bproxy
Version: ${VERSION}
Section: net
Priority: optional
Architecture: ${deb_arch}
Depends: ca-certificates, openssl, apache2-utils | httpd-tools
Maintainer: Pertisk Team <ops@pertisk.tech>
Description: Pertisk BProxy reverse proxy
 Blood rewrite of pertisk-proxy. Lab and staging only until a later security review.
EOF
  cat > "$stage/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
getent group pertisk-bproxy >/dev/null || groupadd -r pertisk-bproxy
getent passwd pertisk-bproxy >/dev/null || useradd -r -g pertisk-bproxy -d /var/lib/pertisk-bproxy -s /usr/sbin/nologin pertisk-bproxy
chown -R pertisk-bproxy:pertisk-bproxy /var/lib/pertisk-bproxy /var/log/pertisk-bproxy
chmod 0750 /var/lib/pertisk-bproxy /var/log/pertisk-bproxy
if command -v systemctl >/dev/null 2>&1; then
  systemctl daemon-reload || true
fi
if [ -f /etc/sysctl.d/99-pertisk-bproxy.conf ]; then
  sysctl -p /etc/sysctl.d/99-pertisk-bproxy.conf >/dev/null 2>&1 || true
fi
EOF
  chmod 0755 "$stage/DEBIAN/postinst"
  local deb="${OUTPUT_DIR}/pertisk-bproxy_${VERSION}_${deb_arch}.deb"
  if command -v dpkg-deb >/dev/null 2>&1; then
    dpkg-deb --build "$stage" "$deb"
  elif command -v docker >/dev/null 2>&1; then
    docker run --rm -v "$stage:/pkg" -v "$OUTPUT_DIR:/out" ubuntu:26.04 \
      dpkg-deb --build /pkg "/out/pertisk-bproxy_${VERSION}_${deb_arch}.deb"
    docker run --rm -v "$OUTPUT_DIR:/out" alpine:3.20 \
      chown -R "$(id -u):$(id -g)" /out
  else
    echo "dpkg-deb unavailable" >&2
    exit 1
  fi
  rm -rf "$stage"
}

build_rpm
build_deb

echo "=== Package artifacts in ${OUTPUT_DIR}/ ==="
ls -la "${OUTPUT_DIR}/"
deb_count=$(find "$OUTPUT_DIR" -maxdepth 1 -name "pertisk-bproxy_*_${deb_arch}.deb" | wc -l | tr -d ' ')
rpm_count=$(find "$OUTPUT_DIR" -maxdepth 1 -name "pertisk-bproxy-${VERSION}-*.${rpm_arch}.rpm" | wc -l | tr -d ' ')
if [ "$deb_count" -lt 1 ] || [ "$rpm_count" -lt 1 ]; then
  echo "::error::Expected DEB and RPM for ${deb_arch}/${rpm_arch}, got deb=${deb_count} rpm=${rpm_count}" >&2
  ls -la "$OUTPUT_DIR" >&2 || true
  exit 1
fi

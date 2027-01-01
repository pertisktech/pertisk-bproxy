#!/usr/bin/env bash
# Build the lab RPM and deploy it to DEPLOY_HOST.
#
# Usage (from repo root):
#   VERSION=0.2.27 DEPLOY_HOST=almalinux@10.1.1.78 ./scripts/build-deploy.sh
#   DEPLOY_HOST=user@proxy.example.com ./scripts/build-deploy.sh
#
# Env:
#   DEPLOY_HOST     — user@host (required)
#   VERSION         — RPM version (default: 0.1.0)
#   REMOTE_DIR      — remote source/build dir (default: ~/pertisk-b-proxy)
#   REMOTE_PATH     — remote RPM upload dir (default: /tmp)
#   DEPLOY_SSH_OPTS — extra ssh/scp/rsync options
#   PACKAGE_BUILD   — 1 (default) build; 0 deploy an existing release/*.rpm
#   SMOKE           — 1 (default) curl health/admin/HTTPS after restart
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

DEPLOY_HOST="${DEPLOY_HOST:?Set DEPLOY_HOST, e.g. almalinux@10.1.1.78}"
VERSION="${VERSION:-0.1.0}"
VERSION="${VERSION#v}"
VERSION="${VERSION#V}"
REMOTE_PATH="${REMOTE_PATH:-/tmp}"
PACKAGE_BUILD="${PACKAGE_BUILD:-1}"
SMOKE="${SMOKE:-1}"
DEPLOY_SSH_OPTS="${DEPLOY_SSH_OPTS:-}"
PACKAGE_NAME="pertisk-bproxy"

# shellcheck disable=SC2086
ssh_run() { ssh $DEPLOY_SSH_OPTS -o BatchMode=yes "$DEPLOY_HOST" "$@"; }
# shellcheck disable=SC2086
scp_run() { scp $DEPLOY_SSH_OPTS "$@"; }

REMOTE_HOME="$(ssh_run 'printf %s "$HOME"')"
REMOTE_DIR="${REMOTE_DIR:-$REMOTE_HOME/pertisk-b-proxy}"
REMOTE_ARCH="$(ssh_run 'uname -m')"
LOCAL_ARCH="$(uname -m)"
LOCAL_OS="$(uname -s)"

echo "==> Deploying ${PACKAGE_NAME} ${VERSION} to ${DEPLOY_HOST} (${REMOTE_ARCH})"

ensure_admin_dist() {
  if [ -f admin/dist/index.html ]; then
    return
  fi
  echo "==> Building admin/dist"
  (cd admin && pnpm install && pnpm build)
  test -f admin/dist/index.html
}

rsync_tree() {
  echo "==> Syncing tree to ${DEPLOY_HOST}:${REMOTE_DIR}"
  # shellcheck disable=SC2086
  rsync -az --delete $DEPLOY_SSH_OPTS \
    --exclude '.git/' \
    --exclude '.blood/' \
    --exclude 'admin/node_modules/' \
    --exclude 'target/' \
    --exclude 'bproxy' \
    --exclude 'bproxy-linux' \
    --exclude '.rpmbuild/' \
    --exclude 'release/' \
    --exclude '.DS_Store' \
    "$ROOT/" \
    "${DEPLOY_HOST}:${REMOTE_DIR}/"
}

build_rpm_on() {
  local where="$1"
  if [ "$where" = local ]; then
    chmod +x scripts/build-rpm.sh
    VERSION="$VERSION" ./scripts/build-rpm.sh
  else
    ssh_run "set -euo pipefail
export PATH=\"\$HOME/.blood/bin:\$PATH\"
cd '$REMOTE_DIR'
chmod +x scripts/build-rpm.sh
if ! command -v blood >/dev/null; then
  echo 'blood is required on the deploy host to build the RPM (expected in PATH or \$HOME/.blood/bin)' >&2
  echo 'install with: curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version 0.0.30' >&2
  exit 1
fi
BLOOD_PIN=\"\$(sed -n 's/.*toolchain: \"\\([0-9.]*\\)\".*/\\1/p' workspace.blood | head -n1)\"
if [ -z \"\$BLOOD_PIN\" ]; then
  echo 'workspace.blood is missing toolchain pin' >&2
  exit 1
fi
export BLOOD_TOOLCHAIN=\"\$BLOOD_PIN\"
if ! blood toolchain list | grep -Eq \"(^|[[:space:]*])\$BLOOD_PIN([[:space:]]|\$)\"; then
  echo \"==> Installing Blood \$BLOOD_PIN on the deploy host\"
  blood toolchain install \"\$BLOOD_PIN\"
fi
if ! command -v rpmbuild >/dev/null; then
  echo 'rpmbuild is required on the deploy host' >&2
  exit 1
fi
if [ ! -f admin/dist/index.html ]; then
  echo 'admin/dist missing on the deploy host; build admin locally and redeploy' >&2
  exit 1
fi
if [ ! -f /usr/local/include/ngtcp2/ngtcp2.h ]; then
  echo 'ngtcp2 headers missing under /usr/local; run scripts/install-h3-libs.sh on the deploy host' >&2
  exit 1
fi
blood build bproxy.main --release --opt 3 -o ./bproxy-linux
BIN_SRC=./bproxy-linux VERSION='$VERSION' ./scripts/build-rpm.sh
"
  fi
}

find_rpm() {
  local dir="$1"
  local match
  match="$(ls -1 "$dir"/${PACKAGE_NAME}-${VERSION}-*.rpm 2>/dev/null | head -n1 || true)"
  if [ -z "$match" ]; then
    echo "RPM not found: $dir/${PACKAGE_NAME}-${VERSION}-*.rpm" >&2
    exit 1
  fi
  printf %s "$match"
}

if [ "$PACKAGE_BUILD" = 1 ]; then
  ensure_admin_dist
  if [ "$LOCAL_OS" = Linux ] && [ "$LOCAL_ARCH" = "$REMOTE_ARCH" ]; then
    build_rpm_on local
    RPM_FILE="$(find_rpm "$ROOT/release")"
  else
    rsync_tree
    build_rpm_on remote
    mkdir -p "$ROOT/release"
    remote_rpm="$(ssh_run "ls -1 ${REMOTE_DIR}/release/${PACKAGE_NAME}-${VERSION}-*.rpm | head -n1")"
    RPM_FILE="$ROOT/release/$(basename "$remote_rpm")"
    scp_run "${DEPLOY_HOST}:${remote_rpm}" "$RPM_FILE"
  fi
else
  RPM_FILE="$(find_rpm "$ROOT/release")"
fi

RPM_BASE="$(basename "$RPM_FILE")"
echo "==> Installing ${RPM_BASE}"
scp_run "$RPM_FILE" "${DEPLOY_HOST}:${REMOTE_PATH}/${RPM_BASE}"

ssh_run "set -euo pipefail
PKG_PATH='${REMOTE_PATH}/${RPM_BASE}'
install_rpm() {
  if command -v dnf >/dev/null 2>&1; then
    sudo dnf install -y \"\$PKG_PATH\"
  elif command -v yum >/dev/null 2>&1; then
    sudo yum localinstall -y \"\$PKG_PATH\"
  else
    sudo rpm -Uvh \"\$PKG_PATH\"
  fi
}
# Lab ngtcp2 1.27 lives in /usr/local. dnf excludes EPEL 1.22, and no RPM
# provides the sonames even though ldconfig already resolves them.
if ! install_rpm; then
  if ldconfig -p | grep -q 'libngtcp2.so.16' && ldconfig -p | grep -q 'libngtcp2_crypto_ossl.so.0'; then
    echo 'dnf could not satisfy ngtcp2 from RPMs; installing with rpm --nodeps against /usr/local libs'
    sudo rpm -Uvh --nodeps \"\$PKG_PATH\"
  else
    echo 'ngtcp2 sonames are missing; refusing --nodeps install' >&2
    exit 1
  fi
fi
if command -v restorecon >/dev/null 2>&1; then
  sudo restorecon -Rv /usr/bin/${PACKAGE_NAME} /etc/${PACKAGE_NAME} /usr/share/${PACKAGE_NAME} /var/lib/${PACKAGE_NAME} /var/log/${PACKAGE_NAME} /usr/lib/systemd/system/${PACKAGE_NAME}.service >/dev/null || true
fi
sudo systemctl daemon-reload
if [ -f /etc/${PACKAGE_NAME}/${PACKAGE_NAME}.conf ]; then
  if grep -q '^PERTISK_ACME_STAGING=' /etc/${PACKAGE_NAME}/${PACKAGE_NAME}.conf; then
    sudo sed -i 's/^PERTISK_ACME_STAGING=.*/PERTISK_ACME_STAGING=0/' /etc/${PACKAGE_NAME}/${PACKAGE_NAME}.conf
  else
    printf '\nPERTISK_ACME_STAGING=0\n' | sudo tee -a /etc/${PACKAGE_NAME}/${PACKAGE_NAME}.conf >/dev/null
  fi
fi
sudo systemctl enable ${PACKAGE_NAME}
sudo systemctl restart ${PACKAGE_NAME}
sleep 1
sudo systemctl is-active --quiet ${PACKAGE_NAME}
echo '=== rpm ==='
rpm -q ${PACKAGE_NAME}
echo '=== status ==='
sudo systemctl --no-pager --full status ${PACKAGE_NAME} | head -20
echo '=== ngtcp2 ==='
ldd /usr/bin/${PACKAGE_NAME} | grep ngtcp2 || true
"

if [ "$SMOKE" = 1 ]; then
  HOST_ONLY="${DEPLOY_HOST##*@}"
  echo "==> Smoke ${HOST_ONLY}"
  sleep 2
  curl -fsS "http://${HOST_ONLY}/healthz"
  echo
  curl -fsS "http://${HOST_ONLY}:9080/api/health"
  echo
  https_ok=0
  for _ in $(seq 1 36); do
    issuer="$(echo | openssl s_client -connect "${HOST_ONLY}:443" -servername admin.blood.pertisk.com -tls1_3 2>/dev/null | openssl x509 -noout -issuer 2>/dev/null || true)"
    if printf %s "$issuer" | grep -q "Let's Encrypt" && ! printf %s "$issuer" | grep -q STAGING; then
      if curl -fsS --resolve "admin.blood.pertisk.com:443:${HOST_ONLY}" "https://admin.blood.pertisk.com/" -o /dev/null -w "https admin.blood.pertisk.com %{http_code}\n"; then
        echo "$issuer"
        https_ok=1
        break
      fi
    fi
    sleep 5
  done
  if [ "$https_ok" != 1 ]; then
    echo "https admin.blood.pertisk.com failed production TLS" >&2
    echo | openssl s_client -connect "${HOST_ONLY}:443" -servername admin.blood.pertisk.com -tls1_3 2>/dev/null | openssl x509 -noout -subject -issuer -dates || true
    exit 1
  fi
  echo "==> journal"
  ssh_run "sudo journalctl -u ${PACKAGE_NAME} -n 30 --no-pager"
fi

echo "==> Deploy complete: ${PACKAGE_NAME} ${VERSION} on ${DEPLOY_HOST}"

#!/usr/bin/env bash
# Write GitHub Release markdown from downloaded package artifacts.
set -euo pipefail

: "${VERSION:?VERSION required}"
: "${GITHUB_REPOSITORY:?GITHUB_REPOSITORY required}"
PACKAGES_DIR="${PACKAGES_DIR:-packages}"
HARBOR_PROXY_IMAGE="${HARBOR_PROXY_IMAGE:-registry.tools.thaidevops.co/pertisk-bproxy/proxy}"
HARBOR_INGRESS_IMAGE="${HARBOR_INGRESS_IMAGE:-registry.tools.thaidevops.co/pertisk-bproxy/ingress}"
HELM_CHART_REPO_URL="${HELM_CHART_REPO_URL:-https://charts.tools.thaidevops.co}"

cat <<EOF
## Packages

| Format | Architecture | File |
|--------|--------------|------|
EOF

for f in $(find "$PACKAGES_DIR" -name '*.deb' -type f | sort); do
  n=$(basename "$f")
  arch="amd64"
  [[ "$n" == *_arm64.deb ]] && arch="arm64"
  echo "| DEB | ${arch} | \`${n}\` |"
done

for f in $(find "$PACKAGES_DIR" -name '*.rpm' -type f | sort); do
  n=$(basename "$f")
  arch="x86_64"
  [[ "$n" == *.aarch64.rpm ]] && arch="aarch64"
  echo "| RPM | ${arch} | \`${n}\` |"
done

for f in $(find "$PACKAGES_DIR" -name '*.tar.gz' -type f | sort); do
  n=$(basename "$f")
  arch="amd64"
  [[ "$n" == *-arm64.tar.gz ]] && arch="arm64"
  echo "| Tarball | ${arch} | \`${n}\` |"
done

cat <<EOF

## RPM install

\`\`\`bash
sudo dnf install ./pertisk-bproxy-${VERSION}-1.*.rpm
sudo systemctl enable --now pertisk-bproxy
\`\`\`

The proxy binary needs ngtcp2 1.23+ and OpenSSL 3.5+ (\`scripts/install-h3-libs.sh\`). Tunnel packages stay on the Rust release train. \`get.sh\` waits until cutover.

## Images

- \`${HARBOR_PROXY_IMAGE}:${VERSION}\`
- \`${HARBOR_INGRESS_IMAGE}:${VERSION}\`

## Helm

\`\`\`bash
helm repo add pertisk ${HELM_CHART_REPO_URL}
helm upgrade --install pertisk-bproxy-ingress pertisk/pertisk-bproxy-ingress \\
  --version ${VERSION} -n pertisk-bproxy --create-namespace
\`\`\`
EOF

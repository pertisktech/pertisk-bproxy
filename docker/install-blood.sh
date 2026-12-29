#!/bin/sh
# Install a pinned Blood toolchain into /opt/blood for container builds.
set -eu
BLOOD_VERSION="${BLOOD_VERSION:-0.0.26}"
export HOME="${HOME:-/root}"
curl -fsSL https://blood-lang.org/install.sh | sh -s -- --version "$BLOOD_VERSION" --root /opt/blood
ln -sfn /opt/blood/bin/blood /usr/local/bin/blood
blood --version

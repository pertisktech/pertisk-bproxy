#!/usr/bin/env bash
# Restore runner ownership of the self-hosted workspace.
# Safe to run before checkout: do not depend on repo files being present.
set -euo pipefail

ROOT="${GITHUB_WORKSPACE:-$(pwd)}"
mkdir -p "$ROOT"
cd "$ROOT"

uid="$(id -u)"
gid="$(id -g)"

needs_reclaim() {
  if [ -e .rpmbuild ]; then
    return 0
  fi
  find . -xdev ! -user "$uid" -print -quit 2>/dev/null | grep -q .
}

reclaim() {
  if command -v docker >/dev/null 2>&1; then
    docker run --rm -v "$ROOT:/ws" alpine:3.20 \
      chown -R "${uid}:${gid}" /ws
    return
  fi
  if command -v sudo >/dev/null 2>&1 && sudo -n true >/dev/null 2>&1; then
    sudo chown -R "${uid}:${gid}" "$ROOT"
    return
  fi
  echo "workspace contains files the runner cannot delete; docker or passwordless sudo is required" >&2
  exit 1
}

if needs_reclaim; then
  echo "reclaiming workspace ownership under $ROOT"
  reclaim
fi

rm -rf .rpmbuild

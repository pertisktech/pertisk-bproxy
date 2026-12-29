#!/usr/bin/env bash
# Build and push the Harbor runtime base used by release docker-build.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

REGISTRY="${CONTAINER_REGISTRY:-registry.tools.thaidevops.co}"
RUNTIME_IMAGE="${HARBOR_RUNTIME_IMAGE:-${REGISTRY}/pertisk-bproxy/runtime}"
TAG="${RUNTIME_TAG:-ubuntu26}"
UBUNTU_SRC="${UBUNTU_SRC:-ubuntu:26.04}"
PLATFORMS="${PLATFORMS:-linux/amd64,linux/arm64}"

echo "Pushing ${RUNTIME_IMAGE}:${TAG} (platforms=${PLATFORMS}, src=${UBUNTU_SRC})"
docker buildx build \
  --platform "${PLATFORMS}" \
  --provenance=false \
  -f docker/Dockerfile.runtime \
  --build-arg "UBUNTU_SRC=${UBUNTU_SRC}" \
  -t "${RUNTIME_IMAGE}:${TAG}" \
  -t "${RUNTIME_IMAGE}:latest" \
  --push \
  .

echo "Done. CI should use RUNTIME_IMAGE=${RUNTIME_IMAGE}:${TAG}"
docker buildx imagetools inspect "${RUNTIME_IMAGE}:${TAG}" | head -30

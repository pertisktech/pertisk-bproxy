#!/usr/bin/env bash
# Build Blood proxy and ingress container images.
#
# Usage:
#   ./scripts/docker-build.sh
#   IMAGE_TAG=t18 PLATFORM=linux/arm64 ./scripts/docker-build.sh
#
# BIN_PROXY / BIN_INGRESS skip the in-image Blood compile and COPY those files.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

IMAGE_TAG="${IMAGE_TAG:-t18}"
PROXY_IMAGE="${PROXY_IMAGE:-pertisk-bproxy}"
INGRESS_IMAGE="${INGRESS_IMAGE:-pertisk-ingress}"
PLATFORM="${PLATFORM:-}"
BLOOD_VERSION="${BLOOD_VERSION:-0.0.26}"
BLOOD_OPT="${BLOOD_OPT:-3}"
BLOOD_CPU="${BLOOD_CPU:-}"

if [ ! -f admin/dist/index.html ]; then
  echo "admin/dist missing; run: (cd admin && pnpm install && pnpm build)" >&2
  exit 1
fi

platform_args=()
if [ -n "$PLATFORM" ]; then
  platform_args=(--platform "$PLATFORM")
fi

proxy_args=(
  "${platform_args[@]}"
  -f docker/Dockerfile.proxy
  -t "${PROXY_IMAGE}:${IMAGE_TAG}"
  --build-arg "BLOOD_VERSION=$BLOOD_VERSION"
  --build-arg "BLOOD_OPT=$BLOOD_OPT"
  --build-arg "BLOOD_CPU=$BLOOD_CPU"
)
ingress_args=(
  "${platform_args[@]}"
  -f docker/Dockerfile.ingress
  -t "${INGRESS_IMAGE}:${IMAGE_TAG}"
  --build-arg "BLOOD_VERSION=$BLOOD_VERSION"
  --build-arg "BLOOD_OPT=$BLOOD_OPT"
  --build-arg "BLOOD_CPU=$BLOOD_CPU"
)

if [ -n "${BIN_PROXY:-}" ]; then
  mkdir -p docker/.bin
  cp -f "$BIN_PROXY" docker/.bin/pertisk-bproxy
  proxy_args+=(--build-arg PREBUILT=1)
fi
if [ -n "${BIN_INGRESS:-}" ]; then
  mkdir -p docker/.bin
  cp -f "$BIN_INGRESS" docker/.bin/pertisk-ingress
  ingress_args+=(--build-arg PREBUILT=1)
fi

echo "==> Building ${PROXY_IMAGE}:${IMAGE_TAG}"
docker build "${proxy_args[@]}" "$ROOT"
echo "==> Building ${INGRESS_IMAGE}:${IMAGE_TAG}"
docker build "${ingress_args[@]}" "$ROOT"
echo "==> Images"
docker images --format '{{.Repository}}:{{.Tag}} {{.ID}} {{.Size}}' | grep -E "^(${PROXY_IMAGE}|${INGRESS_IMAGE}):${IMAGE_TAG} " || true

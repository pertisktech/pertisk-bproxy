#!/usr/bin/env bash
# Assemble multi-arch Harbor images from CI package binaries.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

: "${VERSION:?VERSION required}"

PROXY="${HARBOR_PROXY_IMAGE:-registry.tools.thaidevops.co/pertisk-bproxy/proxy}"
INGRESS="${HARBOR_INGRESS_IMAGE:-registry.tools.thaidevops.co/pertisk-bproxy/ingress}"
RUNTIME_IMAGE="${RUNTIME_IMAGE:-${HARBOR_RUNTIME_IMAGE:-registry.tools.thaidevops.co/pertisk-bproxy/runtime:ubuntu26}}"
PLATFORMS="${PLATFORMS:-linux/amd64,linux/arm64}"
PROVENANCE="${PROVENANCE:-false}"
PUSH="${PUSH:-1}"

if [ ! -f admin/dist/index.html ]; then
  echo "Error: admin/dist/index.html missing" >&2
  exit 1
fi

if ! docker image inspect "$RUNTIME_IMAGE" >/dev/null 2>&1 \
  && ! docker buildx imagetools inspect "$RUNTIME_IMAGE" >/dev/null 2>&1; then
  echo "Runtime image $RUNTIME_IMAGE missing; building docker/Dockerfile.runtime"
  docker buildx build --provenance=false -f docker/Dockerfile.runtime -t pertisk-bproxy-runtime:ci --load .
  RUNTIME_IMAGE=pertisk-bproxy-runtime:ci
fi

IFS=',' read -r -a PLATFORM_LIST <<< "$PLATFORMS"

build_one() {
  local kind="$1"
  local platform="$2"
  local arch="${platform#linux/}"
  local dockerfile binary image tag
  local push_flag=()

  case "$kind" in
    proxy)
      dockerfile=docker/Dockerfile.binary
      binary="pertisk-bproxy-linux-${arch}"
      image="$PROXY"
      ;;
    ingress)
      dockerfile=docker/Dockerfile.ingress.binary
      binary="pertisk-ingress-linux-${arch}"
      image="$INGRESS"
      ;;
    *) echo "bad kind: $kind" >&2; exit 1 ;;
  esac

  if [ ! -f "$binary" ]; then
    echo "Error: missing ${binary}" >&2
    exit 1
  fi

  tag="${image}:${VERSION}-${arch}"
  echo "Building ${tag} (${platform}) from ${binary}"
  if [ "$PUSH" = "1" ]; then
    push_flag=(--push)
  else
    push_flag=(--load)
  fi
  docker buildx build \
    --platform "$platform" \
    --provenance="$PROVENANCE" \
    -f "$dockerfile" \
    --build-arg "RUNTIME_IMAGE=${RUNTIME_IMAGE}" \
    --build-arg "BINARY_FILE=${binary}" \
    -t "$tag" \
    "${push_flag[@]}" \
    .
}

proxy_tags=()
ingress_tags=()
for platform in "${PLATFORM_LIST[@]}"; do
  platform="${platform// /}"
  arch="${platform#linux/}"
  build_one proxy "$platform"
  build_one ingress "$platform"
  proxy_tags+=("${PROXY}:${VERSION}-${arch}")
  ingress_tags+=("${INGRESS}:${VERSION}-${arch}")
done

if [ "$PUSH" = "1" ]; then
  echo "Creating multi-arch manifests for ${VERSION}"
  docker buildx imagetools create \
    -t "${PROXY}:${VERSION}" \
    -t "${PROXY}:v${VERSION}" \
    -t "${PROXY}:latest" \
    "${proxy_tags[@]}"
  docker buildx imagetools create \
    -t "${INGRESS}:${VERSION}" \
    -t "${INGRESS}:v${VERSION}" \
    -t "${INGRESS}:latest" \
    "${ingress_tags[@]}"
fi

echo "Published:"
echo "  ${PROXY}:${VERSION}"
echo "  ${INGRESS}:${VERSION}"

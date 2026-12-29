# Packaging, Docker, and Helm

Blood TLS and cryptography in toolchain 0.0.26 are pre-alpha and unaudited. Lab and staging only. Keep the Rust proxy as the public IPv4 edge until cutover.

## Release binaries

```sh
./scripts/release-build.sh
ARCHES="amd64 arm64" BLOOD_CPU=generic ./scripts/release-build.sh
```

Outputs land in `release/linux-amd64/` and `release/linux-arm64/`:

- `pertisk-bproxy` — reverse proxy (`bproxy.main`, `--release --opt 3`)
- `pertisk-ingress` — Kubernetes ingress (`bingress.main`, `--release --opt 3`)

On x86-64 the Blood default CPU is `x86-64-v3` (AVX2). Older VPS CPUs need `BLOOD_CPU=generic`.

The proxy binary links ngtcp2 and OpenSSL 3.5+. Distro ngtcp2 packages are often too old. Install host libs with `scripts/install-h3-libs.sh`. The ingress binary links libc/libm only.

## RPM

Lab package name stays `pertisk-bproxy`. Build on Linux after `admin/dist` exists:

```sh
./scripts/build-rpm.sh
sudo dnf install ./release/pertisk-bproxy-*.rpm
sudo systemctl enable --now pertisk-bproxy
```

The unit reads `/etc/pertisk-bproxy/pertisk-bproxy.conf` (`LISTEN_*`, `PERTISK_DB_PATH`, `PERTISK_MANAGEMENT_ADDR`). Admin bcrypt uses `htpasswd` from `httpd-tools`. Install also writes `/etc/sysctl.d/99-pertisk-bproxy.conf` and applies it so QUIC UDP buffers are not capped at the kernel default.

## Docker

```sh
(cd admin && pnpm install && pnpm build)
./scripts/docker-build.sh
# or
docker build -f docker/Dockerfile.ingress -t pertisk-ingress:t18 .
docker build -f docker/Dockerfile.proxy -t pertisk-bproxy:t18 .
```

Both images include the Blood binary, `admin/dist`, CA certificates, and `htpasswd`. The proxy image also ships ngtcp2 built against OpenSSL 3.5+. Pass `PREBUILT=1` and place Linux binaries in `docker/.bin/` to skip the in-image compile.

## Helm

Chart: `deploy/helm/pertisk-ingress`. Image, Ingress class, GeoIP mounts, and the management Service stay in values. Kind overrides: `values-kind.yaml`.

```sh
helm upgrade --install pertisk-bproxy-ingress deploy/helm/pertisk-ingress \
  -n pertisk-bproxy --create-namespace
```

## Installer

`scripts/get.sh` waits until cutover criteria pass (T20). Lab cutover notes: [cutover.md](cutover.md).

## CI

Workflows match the Rust proxy layout on self-hosted Linux runners:

- `.github/workflows/test.yml` — `blood test`, `blood lint`, admin build, both image builds
- `.github/workflows/release.yml` — tag `*.*.*`: amd64/arm64 binaries, DEB/RPM/tarball, Harbor images, Helm chart, GitHub Release

Tunnel packages stay on the Rust release train. `get.sh` waits until T20.

Harbor images default to `registry.tools.thaidevops.co/pertisk-bproxy/{proxy,ingress}`. Push the runtime base once with `./build/ci-push-runtime-base.sh`.

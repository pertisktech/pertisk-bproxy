# T18 — Packaging, Helm, Docker

**Phase:** 8  
**Depends on:** T10, T14  
**Rust sources:** `Dockerfile`, `Dockerfile.proxy`, `build/`, `deploy/helm/`, `Makefile`, `.github/workflows/`

## Goal

Install and run the Blood proxy the same way operators install the Rust proxy.

## Work

- [ ] Release build: `blood build … --opt 3` (and LTO/PGO later).
- [ ] Linux amd64 and arm64 artifacts.
- [x] systemd unit + env file (`LISTEN_*`, `PERTISK_DB_PATH`, `PERTISK_MANAGEMENT_ADDR`). Lab RPM: `pertisk-b-proxy`.
- [ ] Docker image that contains the Blood binary, admin dist, and CA certs. H3 images also need ngtcp2/OpenSSL as linked by Blood.
- [ ] Helm chart: swap image, keep values for GeoIP mounts, Ingress class, management service.
- [ ] Install script equivalent to `get.sh` only after cutover criteria pass.
- [ ] CI: `blood test`, `blood lint`, image build.

## Acceptance

- Fresh Linux VM: install package, open admin, add a site, curl the site.
- Helm install in a test cluster brings up the ingress binary (if T16 is done) or documents proxy-mode-only until then.

## Notes

Blood default CPU on x86-64 is `x86-64-v3` (AVX2). Release builds for older VPS CPUs need `BLOOD_CPU=generic` or the matching target.

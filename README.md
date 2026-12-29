# Pertisk BProxy

Blood rewrite of [pertisk-proxy](https://github.com/pertisktech/pertisk-proxy).

HTTP/1.1 and HTTP/2 reverse proxy with routes hot reload, `AUTO_HTTPS` redirect, dual-stack listen, WebSocket splice, SSE, lab TLS 1.3 termination, HTTP/3, gRPC and gRPC-Web passthrough, round-robin upstreams, `file://`, `auto://`, Consul discovery, health probes, Prometheus metrics, access logs, a Rust-compatible SQLite admin store, the management API, the React admin UI, edge auth, rate limits, GET cache, GeoIP, WAF, bot scoring, captcha, lab ACME, Kubernetes Ingress, and tunnel loopback sites. Plan and remaining work: [tasks/README.md](tasks/README.md). Spike notes: [docs/spike-http.md](docs/spike-http.md). TLS notes: [docs/tls.md](docs/tls.md). HTTP/3 notes: [docs/h3.md](docs/h3.md). gRPC notes: [docs/grpc.md](docs/grpc.md). Upstream notes: [docs/upstreams.md](docs/upstreams.md). Metrics notes: [docs/metrics.md](docs/metrics.md). Store notes: [docs/store.md](docs/store.md). Admin notes: [docs/admin.md](docs/admin.md). Edge notes: [docs/edge.md](docs/edge.md). Security notes: [docs/security.md](docs/security.md). Tunnel notes: [docs/tunnel.md](docs/tunnel.md). The Rust `pertisk-tunnel-server` and `pertisk-tunnel-client` packages stay on the current release train.

Current production proxy remains the Rust project at `/Users/dotnetnat/projects/pertisk-tech/pertisk-proxy`.

Blood TLS and cryptography in toolchain 0.0.26 are pre-alpha and unaudited. Use this tree for lab and staging until a later security review.

## Run

```sh
blood test
blood build bproxy.main
(cd admin && pnpm install && pnpm build)
python3 scripts/origin.py &
LISTEN_HTTP=127.0.0.1:18080 ROUTES_CONFIG=examples/routes.yaml ./bproxy
curl -H 'Host: app.example.com' 'http://127.0.0.1:18080/api/x'
```

`LISTEN_HTTP` defaults to `0.0.0.0:8080`. Use `[::]:8080` for dual-stack. Unknown hosts are denied unless `PERTISK_DEFAULT_DENY=false`. `ROUTES_WATCH` defaults to true and reloads on mtime. `AUTO_HTTPS=true` redirects to HTTPS. `/healthz` answers without a configured site. `PERTISK_METRICS_ADDR` defaults to `0.0.0.0:9990`. `PERTISK_MANAGEMENT_ADDR` defaults to `[::]:9080`. `PERTISK_DB_PATH` defaults to `./data/proxy.sqlite`. SIGINT/SIGTERM drain for `PERTISK_GRACE_PERIOD_SECONDS` (default 15). Login with `admin`/`admin` on a fresh DB, then send `Authorization: Bearer <token>`. The management listener serves `admin/dist` after the pnpm build. Vite on `:5173` proxies `/api` to `http://127.0.0.1:9080`.

HTTPS listens on `LISTEN_HTTPS` when file certs, `TLS_CERT_PATH`/`TLS_KEY_PATH`, or stored ACME/uploaded PEMs exist. TLS ALPN is `h2` and `http/1.1`. Native gRPC uses HTTP/2; gRPC-Web uses HTTP/1.1. HTTP/3 binds `LISTEN_H3_UDP` (default same as HTTPS) when `ENABLE_H3` is on. ACME stays on Let's Encrypt staging unless `PERTISK_ACME_STAGING=0`. The lab RPM sets production. See [docs/tls.md](docs/tls.md) and [docs/h3.md](docs/h3.md).

## RPM

Build on Linux x86_64 from the repo root after `admin/dist` exists:

```sh
./scripts/build-rpm.sh
sudo dnf install ./release/pertisk-bproxy-*.rpm
sudo systemctl enable --now pertisk-bproxy
```

Deploy from macOS or Linux:

```sh
VERSION=0.2.27 DEPLOY_HOST=almalinux@10.1.1.78 ./scripts/build-deploy.sh
```

The lab package is `pertisk-bproxy`. The binary is `/usr/bin/pertisk-bproxy`, the unit is `pertisk-bproxy.service`, config is `/etc/pertisk-bproxy/pertisk-bproxy.conf`, data is `/var/lib/pertisk-bproxy`, and the admin UI is `/usr/share/pertisk-bproxy/admin/dist`. Cutover and rollback: [docs/cutover.md](docs/cutover.md).

Release binaries (`--release --opt 3`) for Linux amd64 and arm64: `./scripts/release-build.sh`. Docker images and the Helm chart: [docs/packaging.md](docs/packaging.md).

# Review summary: Rust reverse proxy → Blood

Reviewed: `pertisk-proxy` at `/Users/dotnetnat/projects/pertisk-tech/pertisk-proxy`  
Target repo: `/Users/dotnetnat/projects/blood/pertisk-b-proxy` (empty except `docs/` and `tasks/`)  
Blood toolchain on this machine: `0.0.29`

## Verdict

A Blood rewrite of the **standalone reverse proxy data plane** is technically possible on today's Blood packages: HTTP/1.1, HTTP/2, TLS 1.3, HTTP/3, gRPC framing, SQLite, YAML, Prometheus metrics, rate limits, and a cache package all exist.

A **full product rewrite** is a large, multi-month project. The current tree is about:

| Area | Size |
|------|------|
| Rust data + control plane (`src/`) | ~35,100 lines / 73 files |
| React admin UI | ~13,600 lines / 62 files |
| Tunnel server + client | ~1,200 lines |
| Terraform provider | ~1,600 lines Go |
| Helm, Docker, packaging, scripts | additional ops surface |

Blood 0.0.29 is **pre-alpha**. Official docs state that Blood TLS and cryptography (`pkg/tls`, `pkg/http`, `pkg/jwt`, `std.crypto`) are unaudited and must not be used in production. Treat the first Blood binary as a lab and staging system until that changes.

Recommended path: **phase the data plane first, keep the React admin and Terraform provider, and keep the Rust proxy as the production ingress until cutover tests pass.**

## What the current system is

`pertisk-proxy` is two binaries sharing one Pingora + HTTP/3 data plane:

| Binary | Role |
|--------|------|
| `pertisk-proxy` | Standalone reverse proxy. Sites live in SQLite (or Scylla). Admin UI on `:9080`. |
| `pertisk-proxy-ingress` | Kubernetes Ingress + Gateway API controller. Watches cluster resources and programs the same router. |

Adjacent products:

- React admin: sites, TLS, DNS, WAF, logs, metrics, backup, Kubernetes, tunnels, settings.
- Terraform provider: sites, DNS providers, access lists, WAF policies via the management API.
- `pertisk-tunnel-server` / `pertisk-tunnel-client`: QUIC reverse tunnel so a laptop or LAN host can publish through the VPS proxy.
- Packaging: DEB/RPM/tarball, systemd, Helm chart, Docker images, `get.sh` installer.

### Data plane

Built on Cloudflare Pingora (HTTP/1.1 + HTTP/2, OpenSSL) and Quinn (default HTTP/3) or optional Quiche.

Request path after bind:

1. Host + path route match (exact, prefix, wildcard `*.example.com`, catch-all `*`).
2. Default-deny unknown hosts (`404` / TLS `421`).
3. GeoIP → captcha endpoints → WAF → bot score → challenge or block.
4. Edge policy: route auth (`basic`, `api_key`, `jwt`, `forward`), rate limits, 4xx bans, optional GET cache.
5. Upstream select: `http://`, `https://`, `auto://`, `file://`, `consul://`.
6. Middleware: strip prefix, request/response headers, `X-Real-IP` / `X-Forwarded-For`.
7. Protocol handling: WebSocket upgrade, gRPC / gRPC-Web / Connect JSON, long-lived streams, container-registry-style bodies.
8. Access log + Prometheus counters.

Health on the data plane: `/healthz`, `/readyz`, `/health`, `/live`, `/ready`, `/api/health`.

### Control plane

Management API on Axum, default `[::]:9080`. Auth is session cookie or static API token. Live updates use WebSocket `/api/ws` and SSE `/api/live`.

SQLite tables: `proxy_config`, `dns_providers`, `users`, `sessions`, `certificates`, `smtp_settings`, `s3_settings`, `logging_settings`. Optional Scylla backend for the same admin data, plus an access-log warehouse.

TLS: SNI cert store, uploaded PEMs, ACME HTTP-01 and DNS-01. DNS-01 providers: Cloudflare, DigitalOcean, Route53, GoDaddy, Linode, Hetzner, DuckDNS, Namecheap, OVH, Google Cloud DNS, Azure DNS, Gandi.

### What is tightly coupled to Rust crates

| Need | Current crate / stack |
|------|------------------------|
| Reverse proxy engine | Pingora |
| HTTP/3 | Quinn + rustls (default) or Quiche |
| TLS | OpenSSL + rustls |
| K8s watch | `kube` + `k8s-openapi` |
| ACME | `acme-lib` |
| GeoIP MMDB | `maxminddb` |
| Admin HTTP | Axum |
| DB | rusqlite, optional Scylla driver |
| Password hash | bcrypt |
| Email / S3 | lettre, AWS SDK |

Those crates do not exist in Blood. Blood has its own `http`, `tls`, `quic`, `http.h3`, `grpc`, `bsqlite`, `metrics`, `yaml`, `jwt` packages. Higher-level features (ACME, Kubernetes client, MaxMind, Scylla, SMTP, S3, bcrypt) must be written or bound through FFI.

## Blood fit

Installed catalog that maps to this product:

| Product need | Blood package | Notes |
|--------------|---------------|--------|
| HTTP/1.1 + HTTP/2 server/client, WS, SSE | `http` | Reverse-proxy glue is **not** included. Community proxies (`blood-relay`, `bloodbal`) are HTTP/1.1 only. |
| HTTPS client | `http.tls` | TLS 1.3. |
| Server TLS + SNI identities | `tls`, `tls.io` | TLS 1.3 only. No client certs, no session resumption, no OCSP. |
| HTTP/3 | `http.h3` over `quic` | Early. Single-threaded UDP reactor; needs sharding for multi-core. Links ngtcp2 + OpenSSL. Interop tested against Quinn/h3. |
| gRPC | `grpc` | For implementing gRPC services. Transparent reverse-proxy of gRPC frames still needs H2 stream passthrough. |
| SQLite | `bsqlite`, `sql.sqlite` | Fits the default admin DB. |
| YAML / TOML / JSON | `yaml`, `toml`, `config`, `std.json` | Routes files and settings. |
| Metrics | `metrics` | Prometheus counters/gauges/histograms. Early. |
| Rate limit | `ratelimit` | Token bucket / GCRA. Early. |
| Response cache | `cache` | LRU / TinyLFU + TTL. Early. |
| JWT | `jwt` | Early, unaudited crypto. |
| File watch | `watch` | Routes hot reload. |
| Regex | `regex` | WAF custom rules if needed. |
| IP tables | `trie` | CIDR / GeoIP helpers. |
| Logging | `log` | stderr / file / memory. |
| Tasks | `std.tasks` | Pool, channels, cancel. |

Missing first-party packages: ACME, Kubernetes API, MaxMind MMDB, Scylla/CQL, bcrypt, SMTP, S3, DNS provider SDKs (HTTP JSON APIs can use `http.Client`).

### Hard technical gaps

1. **No Pingora equivalent.** The reverse proxy, connection pooling, hop-by-hop header filter, upgrade splice, and streaming body path must be written on `pkg/http`.
2. **TLS 1.3 only** on Blood's native TLS. The Rust proxy currently accepts TLS 1.2 (`rustls` `tls12`, Pingora OpenSSL). Old clients that speak only TLS 1.2 will fail after cutover unless `tls.openssl` is used on Linux.
3. **HTTP `pkg/http` gRPC note:** gRPC framing lives outside `pkg/http`. Transparent proxying needs streaming H2 + trailers, which `H2Config.streaming()` provides at the socket layer.
4. **HTTP/3 server is single-threaded.** The Rust proxy already isolates H3 on its own runtime. The Blood H3 path needs explicit worker sharding.
5. **Trap in a handler kills the whole process** (`exit 101`). Proxy code must use recoverable errors on untrusted input.
6. **Blood HTTP client refuses private IPs by default.** Loopback and RFC1918 upstreams (the normal reverse-proxy case) need an explicit private-address allow.
7. **Blood version churn.** No back-compat before 1.0. Pin toolchain `0.0.29` and expect rewrites on upgrade.
8. **Scylla, SMTP, S3, bcrypt** have no Blood packages. Defer or bind C libraries.

## What to keep vs rewrite

Keep, with a compatible HTTP API:

- React admin UI (`admin/`)
- Terraform provider (`terraform/`)
- Helm CRDs and most chart values
- SQLite schema
- Env var names where practical (`LISTEN_HTTP`, `PERTISK_MANAGEMENT_ADDR`, …)
- Tunnel protocol, if the existing QUIC tunnel stays in Rust for the first Blood release

Rewrite in Blood:

- Data plane (listeners, router, upstream, TLS, later H3)
- Management API
- SQLite access
- ACME + DNS-01
- Ingress controller (later phase)

Defer past first cutover:

- Scylla config DB and access-log warehouse
- SMTP alerts
- S3 backup
- Rewriting the admin UI in Blood `pkg/ui`
- Rewriting the tunnel in Blood (QUIC exists, protocol work is extra)

## Suggested scope for v0.1 Blood proxy

Must have:

- HTTP/1.1 reverse proxy, host/path routing, hot reload
- TLS 1.3 + SNI + HTTP/2
- WebSocket upgrade
- SQLite-backed sites + management API subset used by Sites / Certificates / Login
- Reused React admin
- `/healthz`, `/metrics`, access log ring

Must have before calling it a pertisk-proxy replacement:

- ACME HTTP-01
- GeoIP + WAF + captcha (parity with current edge)
- HTTP/3
- Packaging + systemd

Later:

- Ingress / Gateway API
- DNS-01 for all current providers
- gRPC / gRPC-Web parity including Omni host quirks
- Tunnel UI
- Scylla / SMTP / S3

## Risks that change the plan

| Risk | Impact | Mitigation |
|------|--------|------------|
| Unaudited Blood TLS | Cannot terminate public HTTPS in production | Lab/staging only; keep Rust proxy at the edge |
| Pre-alpha Blood | API breaks between 0.0.x releases | Pin toolchain; isolate Blood deps behind small wrappers |
| Missing reverse-proxy library | Underestimated data-plane work | T01 spike before any control-plane work |
| TLS 1.2 clients | Compatibility regression | Measure client mix; consider Linux OpenSSL TLS path |
| H3 single-thread | Throughput gap vs Quinn | Shard UDP servers; benchmark against current proxy |
| Handler traps | Full process crash | Recoverable parsing; supervisor restart; fuzz heads |
| Scope: admin + k8s + ACME + H3 | Rewrite never ships | Ship standalone proxy first |

## Recommendation

Proceed with a **Blood data-plane rewrite** in this repo, starting at T00–T01.

Keep the Rust proxy in production. Keep the React admin. Treat Blood TLS as staging-only until an independent review.

Do not start Kubernetes, Scylla, or admin-UI rewrite until the standalone HTTP/1.1 + TLS proxy can serve a real site with the existing admin JSON.

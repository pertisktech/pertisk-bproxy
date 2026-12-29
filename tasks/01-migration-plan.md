# Migration plan

## Goal

Replace the Rust `pertisk-proxy` binary with a Blood binary that can serve the same sites, using the existing React admin where the management API stays compatible.

Production cutover waits until [T20-cutover.md](T20-cutover.md). Until then the Rust proxy stays the public edge.

## Principles

1. **Data plane first.** Routing and reverse proxying unlock every later feature.
2. **Keep the admin UI.** Port JSON, cookies, and paths. Leave React in place.
3. **Keep SQLite.** Same tables so existing `proxy.sqlite` files can be opened after a backup.
4. **One protocol at a time.** HTTP/1.1, then TLS+H2, then WebSocket, then gRPC, then HTTP/3.
5. **Standalone proxy before Ingress.** Kubernetes is a second product on the same data plane.
6. **Lab TLS.** Blood TLS is unaudited. Bind public certificates only in staging.

## Compatibility contracts

Hold these unless a task records a deliberate break.

| Contract | Current behavior |
|----------|------------------|
| Management listen | `PERTISK_MANAGEMENT_ADDR`, default `[::]:9080` |
| Data listen | `LISTEN_HTTP` `:80`, `LISTEN_HTTPS` `:443`, H3 UDP `:443` |
| Health | `/healthz`, `/readyz` on data plane and management |
| Admin auth | login + session; static token optional |
| Config store | SQLite `PERTISK_DB_PATH`, key `current` in `proxy_config` |
| Site model | host, routes, backend, TLS, GeoIP, WAF |
| Default admin | `admin` / `admin` on empty DB (must still force a password change in UI if that is current behavior) |
| Metrics names | keep `pertisk_*` so dashboards survive |
| Terraform | provider talks to `/api/*`; keep those paths |

Password hashes: Rust uses bcrypt. Blood has no bcrypt package. Options, pick one in T08:

- FFI to a C bcrypt library and keep existing hashes.
- On first Blood start, require password reset and store a Blood-supported hash.

## Phases

### Phase 0 — Spike (T00–T01)

Create the Blood workspace. Prove a request can be accepted, routed, and forwarded, including to a loopback upstream, with streaming bodies and hop-by-hop header stripping.

Exit: a written spike note with measured RPS vs a one-route Rust proxy on the same machine, plus a list of `pkg/http` APIs that the real proxy will use.

### Phase 1 — Data plane MVP (T02–T07)

Cleartext and TLS reverse proxy:

- YAML/JSON routes file (`ROUTES_CONFIG`)
- Host/path match, wildcards, default deny
- Upstream HTTP/1.1, streaming, timeouts, 502 on failure
- WebSocket
- TLS 1.3, SNI, HTTP/2
- Multiple upstreams, round-robin
- `file://` static
- Health, metrics, access log, graceful drain

Exit: `curl` through the Blood proxy to a local backend on HTTP and HTTPS, with SNI certs loaded from PEM files.

### Phase 2 — Control plane (T08–T10)

- Open existing SQLite schema
- Management API: login, config get/put/reload, certificates, routes, health
- Serve the built React admin from the Blood process
- Apply config from DB into the live router without restart where the Rust proxy already hot-reloads

Exit: log into the existing admin UI against the Blood process and add a site that starts proxying.

### Phase 3 — Edge policy (T11–T12)

Auth, rate limits, cache, Consul discovery, GeoIP TSV/MMDB, WAF builtins, bot score, captcha page.

Exit: Admin Advanced tab settings take effect on the data plane.

### Phase 4 — ACME (T13)

HTTP-01 first. DNS-01 Cloudflare next. Remaining DNS providers after those two work.

Exit: a staging Let's Encrypt cert is issued and served via SNI.

### Phase 5 — HTTP/3 and gRPC (T14–T15)

H3 listener sharing the same router and cert store. Transparent gRPC / gRPC-Web / WebSocket-already-done.

Exit: `curl --http3` and a gRPC client succeed through the proxy.

### Phase 6 — Kubernetes (T16)

Ingress + Gateway API watch loop, leader election, Helm chart binary swap.

Exit: an Ingress object creates a working route in a test cluster.

### Phase 7 — Tunnel (T17)

Keep the Rust tunnel binaries for v1, or rewrite later on Blood `quic`. Admin Tunnels page only needs the status URL.

### Phase 8 — Ship and optional extras (T18–T19)

Docker, systemd, DEB/RPM. Scylla, SMTP, S3 only if still required.

### Phase 9 — Cutover (T20)

Dual-run, traffic shadow or host-by-host move, rollback to Rust.

## Explicit non-goals for the first Blood release

- Blood rewrite of the React admin
- Blood rewrite of the Terraform provider
- Production claim on unaudited TLS
- Feature-complete DNS-01 for every provider on day one
- Scylla as a hard dependency

## Suggested workspace layout

See [02-architecture.md](02-architecture.md).

## Testing strategy

- Unit tests next to Blood modules (`*_tests.blood`).
- `http.Call.Loopback` for management API tests.
- Integration: Blood proxy + local origin + `curl` / `h2load` / `h3` client.
- Compatibility: React admin against Blood management API.
- Benchmarks: `blood bench` for router match; external `wrk`/`h2load` against the process.
- Fuzz: HTTP head parser inputs, route host strings, TLS SNI names.
- Keep a golden routes JSON exported from a real Rust `proxy.sqlite`.

## Rollback

The Blood binary uses the same listen ports, so cutover is process swap. Rollback is: stop Blood, start Rust `pertisk-proxy`, restore SQLite backup if the Blood process migrated the schema.

Take a SQLite copy before the first Blood process opens a production DB.

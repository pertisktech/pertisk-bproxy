# Target architecture

## Workspace

```text
pertisk-b-proxy/
  workspace.blood
  package.blood                 # optional root if not using workspace-only
  apps/
    proxy/                      # pertisk-b-proxy binary (proxy mode)
    ingress/                    # later: Kubernetes controller binary
  pkg/
    config/                     # site/backend/tls types, YAML+JSON load
    router/                     # host/path match, wildcard, default deny
    proxy/                      # reverse proxy engine (H1/H2)
    tlsfront/                   # SNI cert store, HTTPS listener
    upstream/                   # pools, LB, health, consul, file://
    edge/                       # auth, rate limit, cache
    security/                   # geoip, waf, bot, captcha
    store/                      # SQLite admin DB
    admin/                      # management API + static admin files
    metrics/                    # pertisk_* series
    acme/                       # HTTP-01 / DNS-01
    h3front/                    # later HTTP/3 listener
    k8s/                        # later Ingress/Gateway watch
  admin/                        # copied or vendored React UI (keep TypeScript)
  tasks/                        # this plan
  docs/
```

Pin `toolchain: "0.0.29"` in `workspace.blood`.

## Process model (proxy mode)

```text
                 :9080 management
                      │
                      ▼
              admin API + React SPA
                      │
                      ▼
                 SQLite store  ──apply──►  shared Router snapshot
                                              │
     :80 HTTP ──┐                             │
     :443 TLS+H2┼── proxy engine ─────────────┤
     :443 H3 ───┘         │                   │
                          ▼                   ▼
                     upstream pool      edge + security
                          │
                          ▼
                     origin servers
```

Share one immutable router snapshot (`std.sync.Shared`) across listeners. Config reload builds a new snapshot and swaps it.

HTTP/3 runs on its own UDP reactor(s), same as the Rust proxy isolates H3 from the TCP stack.

## Request path

1. Parse head with Blood `http` limits (smuggling-safe).
2. Resolve client IP (socket peer, then `X-Forwarded-For` / `X-Real-IP` when the peer is a trusted proxy).
3. Match host (`exact` → `*.suffix` longest → `*`).
4. Default-deny unknown host.
5. Match path (exact, then longest prefix).
6. Serve local health, ACME HTTP-01, and captcha paths on the data plane.
7. GeoIP → captcha cookie → WAF → bot.
8. Route auth and rate limits.
9. Optional cache lookup for GET.
10. Pick upstream, inject forwarded headers, strip hop-by-hop headers.
11. Stream request and response. Splice WebSocket after 101.
12. Record metrics and access log.

## Mapping from Rust modules

| Rust | Blood package |
|------|----------------|
| `src/router.rs`, `src/proxy_config.rs`, `src/routes_config.rs` | `pkg/config`, `pkg/router` |
| `src/proxy/*`, `src/server.rs` | `pkg/proxy`, `pkg/tlsfront` |
| `src/tls/*` | `pkg/tlsfront`, `pkg/acme` |
| `src/h3/*` | `pkg/h3front` |
| `src/edge/mod.rs` | `pkg/edge`, `pkg/upstream` |
| `src/geoip.rs`, `src/security/*` | `pkg/security` |
| `src/db/*` | `pkg/store` |
| `src/api/*` | `pkg/admin` |
| `src/metrics.rs`, `src/access_log.rs`, `src/log.rs` | `pkg/metrics` |
| `src/ingress/*` | `pkg/k8s`, `apps/ingress` |
| `admin/` | keep as `admin/` |
| `tunnel/` | keep Rust in v1 |

## Blood services to provide in `main`

```text
std.sys.Host
std.tasks.PoolTasks
http.Client.Host          # or a proxy-specific client that allows private IPs
tls / tls.io as required by the listener
quic.Native               # only when H3 is enabled
```

Grant transitive caps in `workspace.blood` (`http` → `tls.io` needs `.Fs` `.Net`, and so on). Run `blood pkg add` and paste the printed `Dep` / `Grant` lines.

## Config sources (priority)

1. Process environment
2. SQLite runtime-env overrides (proxy mode)
3. SQLite `proxy_config` document
4. `ROUTES_CONFIG` file, only as migrate-on-empty (same as Rust today)

## Security boundaries

- Management API stays off the public data-plane ports. Default bind can stay dual-stack `:9080`; production conf currently uses that, older pkg conf used loopback.
- Upstream TLS verify: match current behavior for lab backends (Rust skips verify for some self-signed tunnel origins). Record the exact rule in T06.
- Captcha cookies stay HMAC-signed. Blood `jwt` / `std.crypto` are unaudited; document that.
- Do not log certificate private keys, DNS tokens, or session secrets.

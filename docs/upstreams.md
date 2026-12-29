# Upstreams, load balancing, and discovery

Blood toolchain 0.0.26. Lab only: Blood TLS and crypto are unaudited.

## Schemes

`bp.router.parse_upstream` matches the Rust proxy:

| Input | Address | TLS |
| --- | --- | --- |
| `http://host:port` / `host:port` | `host:port` | no |
| `https://host` | `host:443` | yes |
| `auto://host` | `auto:host:443` | probed |
| `file:///var/www` | `file:/var/www` | n/a |
| `consul://web` | `consul:web` | no |

`localhost` becomes `127.0.0.1`. Trailing `;` is stripped.

## HTTPS origins and skip-verify

Rust `configure_upstream_peer` sets `peer.options.verify_cert = false` for every TLS origin. The comment in that code is: internal upstreams (Proxmox, etc.) often use self-signed certs.

Blood `http.PipeLane.Live` dials `https://` with `tls.TrustStore.system()`. `ClientReactorConfig` has no skip-verify switch. Lab rule for this tree:

- `https://` origins are forwarded and the origin certificate must chain to the platform trust store.
- Self-signed lab origins (Proxmox-style) fail TLS until the Blood client exposes skip-verify.
- Do not treat this as matching the Rust skip-verify rule.

Blood TLS remains unaudited.

## `auto://`

On first use, the proxy opens TCP, sends a TLS 1.0 ClientHello, and treats a first response byte of `0x16` as TLS. Connect failure on port 443 is treated as TLS. The result is cached for 300 seconds. Probe reads wait up to 400 ms so a plain HTTP origin does not stall the reactor.

## `file://`

`safe_file` joins the URL path under the root, rejects `..` and NUL, and maps `/` to `index.html`. MIME types follow the Rust table. Missing files return 404.

## Load balancing

Rust `apply.rs` still routes a backend to `upstreams.first()`. This Blood proxy keeps every upstream.

- Round-robin is live, including weights.
- `least-connections` and `ip-hash` parse from config and use round-robin. Those algorithms are not selected in the current Rust apply/runtime path.
- Optional `health_path` + `health_interval_secs` skip members that fail a 2xx GET. Interval `0` disables checks. Unknown members stay eligible until the first check.

## Consul

When the routes document has `consul.address`, the ticker polls every 5 seconds:

`GET {address}/v1/health/service/{name}?passing=true`

Optional `dc` query and `X-Consul-Token`. Service.Address wins over Node.Address. An empty live set returns 503. A refresh that returns no endpoints keeps the previous set, matching Rust `consul_refresh`.

## Connection pool

`PipeLane` uses Blood client idle keep-alive:

- `max_idle_per_host`: 8
- `max_idle_total`: 64
- `idle_pool_timeout_ms`: 30000

Those are the Blood 0.0.26 defaults, set explicitly on the proxy client config.

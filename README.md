# pertisk-b-proxy

Blood rewrite of [pertisk-proxy](https://github.com/pertisktech/pertisk-proxy).

HTTP/1.1 reverse proxy with routes hot reload, `AUTO_HTTPS` redirect, dual-stack listen, WebSocket splice, SSE, lab TLS 1.3 termination, round-robin upstreams, `file://`, `auto://`, Consul discovery, health probes, Prometheus metrics, access logs, and a Rust-compatible SQLite admin store is in this tree. Plan and remaining work: [tasks/README.md](tasks/README.md). Spike notes: [docs/spike-http.md](docs/spike-http.md). TLS notes: [docs/tls.md](docs/tls.md). Upstream notes: [docs/upstreams.md](docs/upstreams.md). Metrics notes: [docs/metrics.md](docs/metrics.md). Store notes: [docs/store.md](docs/store.md).

Current production proxy remains the Rust project at `/Users/dotnetnat/projects/pertisk-tech/pertisk-proxy`.

Blood TLS and cryptography in toolchain 0.0.26 are pre-alpha and unaudited. Use this tree for lab and staging until a later security review.

## Run

```sh
blood test
blood build bproxy.main
python3 scripts/origin.py &
LISTEN_HTTP=127.0.0.1:18080 ROUTES_CONFIG=examples/routes.yaml ./bproxy
curl -H 'Host: app.example.com' 'http://127.0.0.1:18080/api/x'
```

`LISTEN_HTTP` defaults to `0.0.0.0:8080`. Use `[::]:8080` for dual-stack. Unknown hosts are denied unless `PERTISK_DEFAULT_DENY=false`. `ROUTES_WATCH` defaults to true and reloads on mtime. `AUTO_HTTPS=true` redirects to HTTPS. `/healthz` answers without a configured site. `PERTISK_METRICS_ADDR` defaults to `0.0.0.0:9990`. SIGINT/SIGTERM drain for `PERTISK_GRACE_PERIOD_SECONDS` (default 15).

HTTPS listens on `LISTEN_HTTPS` when `tls:` file certs or `TLS_CERT_PATH`/`TLS_KEY_PATH` exist. Blood `run_tls` currently speaks HTTP/1.1 only. See [docs/tls.md](docs/tls.md).

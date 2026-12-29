# HTTP reverse-proxy spike

Blood `0.0.26`. Date: 2026-12-29.

## Verdict

**Go for Phase 1 HTTP/1.1 data plane.** `http.Exchange` + `Outcome.Pipe` + `http.PipeLane.Live` reverse-proxies loopback HTTP. The process stays up after parse errors and refused origins.

Keep the Rust proxy as the public edge. Blood TLS is still lab-only.

## API choices

- Listen: `http.listen_on` + `http.serve_exchange_on`. `LISTEN_HTTP=0.0.0.0:18080` bound every IPv4 interface.
- Match: `bp.router` host/path table loaded from `ROUTES_CONFIG`.
- Forward: `Outcome.Pipe` with `PipeConfig.client.with_allow_http(true).with_allow_private_ips(true)`.
- Lookup: `http.DnsLookup` (IP literals skip DNS).
- Catch-all Blood route: `/*rest` for GET/HEAD/POST/PUT/PATCH/DELETE/OPTIONS.
- Body cap: `Config.max_body = 32 MiB`. Default Blood cap is 1 MiB.

## Spike answers

1. **Listen `0.0.0.0` and forward to `127.0.0.1`:** yes. Private IPs and cleartext must be enabled; Blood defaults refuse both and return 502.
2. **Streaming:** response bodies are spliced (`Transfer-Encoding: chunked` on the client hop). A 64 KiB POST reached the origin (`posted=65536`). Inbound bodies are still buffered up to `max_body` before `handle`; `BodyPlan.Pipe` is not a full request-stream lane yet.
3. **Hop-by-hop strip:** request `Connection`, `Keep-Alive`, `TE`, `Upgrade`, and `Connection`-nominated names are dropped. PipeLane strips hop-by-hop on the origin response.
4. **HTTPS + HTTP/2 + SNI:** TLS 1.3 HTTP/1.1 and SNI landed in T05. HTTP/2 is blocked by `BoundServer.run_tls` ALPN (`http/1.1` only). See [docs/tls.md](tls.md).
5. **WebSocket splice:** T04. Origin handshake runs first, then client `101`, then a worker splices bytes. Cleartext WS still uses Blood `std.crypto` for `Sec-WebSocket-Accept` (unaudited).
6. **Refused origin:** `502 Bad Gateway`. `/healthz` stayed `200` after the origin was killed.
7. **Parse error:** `NOTHTTP` got `400`. The next request still returned `200`.
8. **Rough loopback timing:** 50 serial proxied GETs, Python origin, p50 `0.30 ms`, p99 `0.56 ms`, max `4.83 ms`. This is a smoke number, not a comparison with the Rust proxy.

## Limits and blockers

- Blood HTTP client writes `Host` from the origin URL and rejects a caller `Host` (`is_valid_request_header` forbids `Host`, `Content-Length`, `Transfer-Encoding`). Public hostname is sent as `X-Forwarded-Host`. Origin virtual-host `Host` preservation waits on a client override.
- Socket peer address is not on `RequestMeta`, so `X-Real-IP` is not injected yet. Inbound `X-Real-IP` is dropped.
- HTTPS origins are forwarded by T06 and verified against system roots. See [docs/upstreams.md](upstreams.md).
- `LISTEN_HTTP=[::]:PORT` binds dual-stack. Default remains IPv4 `0.0.0.0`.
- `AUTO_HTTPS=true` returns 308 to HTTPS. HTTPS listens when a file cert is loaded.
- `ROUTES_WATCH` polls `Fs.stat` every 500 ms and swaps the route table.
- HTTP/2 reverse proxy and TLS 1.2 remain open. Blood TLS is TLS 1.3 only.
- Piped requests disable client total/idle timeouts so SSE can stay open. Server `idle_ms` / `write_ms` are 300 s.
- Default Blood client timeouts otherwise: connect 10s, headers 30s. PipeLane maps refused connects to 502 and header timeouts to 504.
- Inbound request bodies are still buffered; WebSocket splices run one at a time on a worker.

## Reproduce

```sh
blood build bproxy.main
python3 scripts/origin.py &
LISTEN_HTTP=127.0.0.1:18080 ROUTES_CONFIG=examples/routes.yaml ./bproxy
curl -H 'Host: app.example.com' 'http://127.0.0.1:18080/api/x?z=1'
```

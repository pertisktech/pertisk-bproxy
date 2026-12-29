# HTTP reverse-proxy spike

Blood `0.0.26`. Date: 2026-12-29.

## Verdict

**Go for Phase 1 HTTP/1.1 data plane.** `http.Exchange` reverse-proxies loopback HTTP with a raw origin hop that preserves the public `Host`. The process stays up after parse errors and refused origins.

Keep the Rust proxy as the public edge. Blood TLS is still lab-only.

## API choices

- Listen: `http.listen_on` + `http.serve_exchange_on`. `LISTEN_HTTP=0.0.0.0:18080` bound every IPv4 interface.
- Match: `bp.router` host/path table loaded from `ROUTES_CONFIG`.
- Forward: raw HTTP/1.1 origin hop that writes the public `Host`. Ordinary replies are buffered; SSE uses `Outcome.Pull`.
- Lookup: `http.DnsLookup` (IP literals skip DNS).
- Catch-all Blood route: `/*rest` for GET/HEAD/POST/PUT/PATCH/DELETE/OPTIONS.
- Body cap: `Config.max_body = 32 MiB`. Default Blood cap is 1 MiB.

## Spike answers

1. **Listen `0.0.0.0` and forward to `127.0.0.1`:** yes. Private IPs and cleartext must be enabled; Blood defaults refuse both and return 502.
2. **Streaming:** ordinary origin replies are buffered. SSE uses `Outcome.Pull`. A 64 KiB POST reached the origin (`posted=65536`). Owned HTTP/1.1, HTTP/2, and HTTP/3 fronts stream inbound Content-Length and chunked bodies to the origin after the request head; a paused upload is visible at the origin after the first body byte. Blood `Exchange` still buffers inbound bodies, so public listeners own their sockets instead of using `BodyPlan.Pipe`.
3. **Hop-by-hop strip:** request `Connection`, `Keep-Alive`, `TE`, `Upgrade`, and `Connection`-nominated names are dropped. Origin response hop-by-hop names are not copied to the client.
4. **HTTPS + HTTP/2 + SNI:** TLS 1.3 terminates with ALPN `h2` and `http/1.1`. See [docs/tls.md](tls.md).
5. **WebSocket splice:** T04. Origin handshake runs first, then client `101`, then a worker splices bytes. Cleartext WS still uses Blood `std.crypto` for `Sec-WebSocket-Accept` (unaudited).
6. **Refused origin:** `502 Bad Gateway`. `/healthz` stayed `200` after the origin was killed.
7. **Parse error:** `NOTHTTP` got `400`. The next request still returned `200`.
8. **Rough loopback timing:** 50 serial proxied GETs, Python origin, p50 `0.30 ms`, p99 `0.56 ms`, max `4.83 ms`. This is a smoke number, not a comparison with the Rust proxy.

## Limits and blockers

- Blood HTTP client writes `Host` from the origin URL and rejects a caller `Host`. Origin hops therefore use a raw HTTP/1.1 client that writes the inbound public `Host` (port stripped) and still sends `X-Forwarded-Host`.
- Socket peer address is not on `RequestMeta`. Cleartext HTTP accepts on `LISTEN_HTTP` and serves owned HTTP/1.1 with the socket peer. HTTP, HTTPS, HTTP/2, and HTTP/3 inject `X-Real-IP` plus an appended `X-Forwarded-For` hop. Inbound `X-Real-IP` is dropped.
- HTTPS origins are forwarded by T06 and verified against system roots. See [docs/upstreams.md](upstreams.md).
- `LISTEN_HTTP=[::]:PORT` binds dual-stack. Default remains IPv4 `0.0.0.0`.
- `AUTO_HTTPS=true` returns 308 to HTTPS. HTTPS listens when a file cert is loaded.
- `ROUTES_WATCH` polls `Fs.stat` every 500 ms and swaps the route table.
- HTTP/2 reverse proxy and TLS 1.2 remain open. Blood TLS is TLS 1.3 only.
- SSE uses `Outcome.Pull` with a long origin header timeout. Server `idle_ms` / `write_ms` are 300 s.
- Origin connect timeout is 10s; header timeout is 30s. Refused connects map to 502 and header timeouts to 504.
- HTTP/2 origin hops still buffer the inbound body. WebSocket splices run one at a time on a worker.

## Reproduce

```sh
blood build bproxy.main
python3 scripts/origin.py &
LISTEN_HTTP=127.0.0.1:18080 ROUTES_CONFIG=examples/routes.yaml ./bproxy
curl -H 'Host: app.example.com' 'http://127.0.0.1:18080/api/x?z=1'
```

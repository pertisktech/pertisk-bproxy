# T03 — HTTP/1.1 reverse proxy

**Phase:** 1  
**Depends on:** T02  
**Rust sources:** `src/proxy/mod.rs`, `src/proxy/forward.rs`, `src/server.rs`

## Goal

Forward matched HTTP/1.1 requests to an `http://` upstream.

## Work

- [x] Listen on `LISTEN_HTTP` (default `0.0.0.0:80` in prod; high ports in tests). Dual-stack `[::]` if Blood sockets allow `IPV6_V6ONLY=0`.
- [x] Resolve forward plan: peer host/port, path rewrite, strip prefix.
- [ ] Inject `X-Forwarded-For`, `X-Real-IP`, `X-Forwarded-Proto`, `Host` policy matching current `forward_client_ip`.
- [x] Strip hop-by-hop headers both ways.
- [x] Timeouts: connect, headers, idle body. Map failures to 502/504.
- [x] Allow private/loopback upstreams (Blood HTTP client denies them by default).
- [x] Keep-alive on the client side; decide upstream pooling vs connection-per-request (pool is the target).
- [x] `AUTO_HTTPS`: redirect HTTP to HTTPS when enabled.
- [x] Unknown route after host match: 404.
- [x] Integration tests with a local origin.

## Acceptance

- `curl -H 'Host: app.example.com' http://127.0.0.1:$PORT/api/x` hits the origin with the rewritten path.
- Origin down → 502, proxy process stays up.
- Request smuggling cases from RFC 9112 (duplicate `Content-Length`, `CL` + `TE`) are rejected.

## Notes

Blood `http.serve` defaults to loopback. Use `http.listen_on(http.ANY_ADDR, port)` or equivalent for non-local binds.

Lab default bind is `0.0.0.0:8080`. `LISTEN_HTTP=[::]:PORT` binds dual-stack (`IPV6_V6ONLY=0`); `[::1]:PORT` is IPv6 loopback. `AUTO_HTTPS=true` returns 308 to `https://host/path`. HTTPS listen is T05. Blood's HTTP client writes `Host` from the origin URL, so the public hostname is forwarded as `X-Forwarded-Host`. Socket peer IP is not on `RequestMeta` yet, so `X-Real-IP` waits on that API. Inbound `X-Real-IP` is dropped. Smuggling rejection is Blood's HTTP/1.1 parser.

# T03 — HTTP/1.1 reverse proxy

**Phase:** 1  
**Depends on:** T02  
**Rust sources:** `src/proxy/mod.rs`, `src/proxy/forward.rs`, `src/server.rs`

## Goal

Forward matched HTTP/1.1 requests to an `http://` upstream.

## Work

- [ ] Listen on `LISTEN_HTTP` (default `0.0.0.0:80` in prod; high ports in tests). Dual-stack `[::]` if Blood sockets allow `IPV6_V6ONLY=0`.
- [ ] Resolve forward plan: peer host/port, path rewrite, strip prefix.
- [ ] Inject `X-Forwarded-For`, `X-Real-IP`, `X-Forwarded-Proto`, `Host` policy matching current `forward_client_ip`.
- [ ] Strip hop-by-hop headers both ways.
- [ ] Timeouts: connect, headers, idle body. Map failures to 502/504.
- [ ] Allow private/loopback upstreams (Blood HTTP client denies them by default).
- [ ] Keep-alive on the client side; decide upstream pooling vs connection-per-request (pool is the target).
- [ ] `AUTO_HTTPS`: redirect HTTP to HTTPS when enabled.
- [ ] Unknown route after host match: 404.
- [ ] Integration tests with a local origin.

## Acceptance

- `curl -H 'Host: app.example.com' http://127.0.0.1:$PORT/api/x` hits the origin with the rewritten path.
- Origin down → 502, proxy process stays up.
- Request smuggling cases from RFC 9112 (duplicate `Content-Length`, `CL` + `TE`) are rejected.

## Notes

Blood `http.serve` defaults to loopback. Use `http.listen_on(http.ANY_ADDR, port)` or equivalent for non-local binds.

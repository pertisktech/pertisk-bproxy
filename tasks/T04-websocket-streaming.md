# T04 — WebSocket and streaming bodies

**Phase:** 1  
**Depends on:** T03  
**Rust sources:** `src/proxy/grpc.rs` (`is_websocket_upgrade`), `src/proxy/mod.rs`

## Goal

Pass upgraded WebSocket connections and long-lived streams without buffering the whole body.

## Work

- [ ] Detect `Connection: Upgrade` + `Upgrade: websocket`.
- [ ] Forward the handshake, then splice bytes both ways until either side closes.
- [ ] Disable idle timeouts that would kill healthy sockets, matching current long-lived session handling.
- [ ] Stream request bodies (chunked and content-length) to upstream.
- [ ] Stream response bodies, including SSE (`text/event-stream`).
- [ ] Client disconnect closes the upstream side.
- [ ] Tests: echo WebSocket, SSE origin, multi-megabyte download.

## Acceptance

- A browser or `websocat` session through the proxy stays up for several minutes.
- SSE events arrive incrementally (`curl -N`).

## Notes

Blood HTTP documents WebSocket handshakes and uses `std.crypto` even on cleartext. Record that audit caveat in the spike/docs.

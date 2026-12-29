# T04 — WebSocket and streaming bodies

**Phase:** 1  
**Depends on:** T03  
**Rust sources:** `src/proxy/grpc.rs` (`is_websocket_upgrade`), `src/proxy/mod.rs`

## Goal

Pass upgraded WebSocket connections and long-lived streams without buffering the whole body.

## Work

- [x] Detect `Connection: Upgrade` + `Upgrade: websocket`.
- [x] Forward the handshake, then splice bytes both ways until either side closes.
- [x] Disable idle timeouts that would kill healthy sockets, matching current long-lived session handling.
- [x] Stream request bodies (chunked and content-length) to upstream.
- [x] Stream response bodies, including SSE (`text/event-stream`).
- [x] Client disconnect closes the upstream side.
- [x] Tests: echo WebSocket, SSE origin, multi-megabyte download.

## Acceptance

- A browser or `websocat` session through the proxy stays up for several minutes.
- SSE events arrive incrementally (`curl -N`).

## Notes

Blood HTTP documents WebSocket handshakes and uses `std.crypto` even on cleartext. Record that audit caveat in the spike/docs.

Handshake is completed against the origin before the client `101`. Splice runs on a worker because Blood `fork` cannot move a non-`Shareable` job; a second WebSocket waits until the first splice finishes.

Owned HTTP/1.1, HTTP/2, and HTTP/3 fronts route on the request head, then stream Content-Length and chunked bodies to the HTTP/1.1 origin. A paused upload reaches the origin after the first body byte. Blood `Exchange` still buffers inbound bodies, so `BodyPlan.Pipe` stays unused; public listeners own their sockets. HTTP/2 origin hops and gRPC still collect the inbound body before the origin request. The body cap remains 32 MiB.

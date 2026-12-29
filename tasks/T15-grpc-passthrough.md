# T15 — gRPC and gRPC-Web passthrough

**Phase:** 5  
**Depends on:** T04, T05  
**Rust sources:** `src/proxy/grpc.rs`

## Goal

Transparently proxy gRPC, gRPC-Web, and Connect JSON the way the Rust proxy does today, including Omni host quirks if those sites still matter.

## Work

- [x] Classify requests by `Content-Type` (`application/grpc`, `application/grpc-web`) and Connect headers.
- [x] HTTP/2 downstream with streaming mode and trailers (`grpc-status`, `grpc-message`).
- [x] h2c upstream where the origin requires it.
- [x] gRPC-Web on HTTP/1.1.
- [x] Long-lived streams: do not apply short idle timeouts.
- [x] Cookie header merge behavior from the Rust module.
- [x] Omni-specific host rules only if still in production use; otherwise gate them behind config.
- [x] Metric `pertisk_grpc_requests_total`.

## Acceptance

- A unary gRPC call through TLS+H2 returns the origin status and trailers.
- gRPC-Web from a browser origin works for the same service.

## Notes

`pkg/grpc` is for implementing gRPC servers. Prefer raw H2 passthrough so the proxy stays protocol-agnostic. Use `pkg/grpc` only if passthrough cannot carry trailers.

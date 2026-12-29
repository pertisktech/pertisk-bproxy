# T14 — HTTP/3

**Phase:** 5  
**Depends on:** T05, T07  
**Rust sources:** `src/h3/*`, `src/http3_options.rs`

## Goal

Advertise and serve HTTP/3 on UDP, sharing router, cert store, and edge policy with TCP.

## Work

- [ ] Bind `LISTEN_H3_UDP` (default same port as HTTPS).
- [ ] Use `pkg/http.h3` + `pkg/quic` (ngtcp2 + OpenSSL). Grant FFI.
- [ ] SNI certs for QUIC.
- [ ] Same request path as H2: match, security, upstream over HTTP/1.1 to origin (current Rust H3 does this).
- [ ] `Alt-Svc` on HTTPS responses; per-site `http3_alt_svc_enabled`.
- [ ] `ENABLE_H3` flag.
- [ ] Metrics `pertisk_h3_requests_total` and per-host H3 counters.
- [ ] Shard multiple H3 servers if one reactor cannot use the machine (Blood H3 server is single-threaded).
- [ ] Access log sink for H3 requests.
- [ ] Interop: `curl --http3`, and against a browser if available.

## Acceptance

- HTTPS response includes `Alt-Svc: h3=":443"`.
- HTTP/3 GET to a configured site returns the origin body.
- TCP HTTPS keeps working while H3 is enabled.

## Host deps

macOS: `brew install libngtcp2 openssl`. Linux: ngtcp2 + OpenSSL 3.5+ with QUIC TLS callbacks.

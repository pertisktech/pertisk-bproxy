# T01 — Capability spike

**Phase:** 0  
**Depends on:** T00  
**Blocks:** all data-plane tasks

## Goal

Prove Blood can reverse-proxy before investing in admin, ACME, or Kubernetes.

## Questions the spike must answer

1. Can `pkg/http` accept HTTP/1.1 on `0.0.0.0` and forward to `127.0.0.1` (private IPs allowed)?
2. Can bodies stream without buffering the whole payload (large POST and chunked response)?
3. Are hop-by-hop headers stripped (`Connection`, `Keep-Alive`, `TE`, `Upgrade`, `Proxy-Connection`)?
4. Can the HTTPS listener present a PEM cert via SNI and speak HTTP/1.1 and HTTP/2?
5. Can a WebSocket `Upgrade` be spliced to an upstream?
6. What happens on upstream timeout and connection refuse (must be 502/504, process stays up)?
7. Does a parse error in one request leave other connections alive?
8. Rough RPS and p99 vs the current Rust proxy for a 1 KiB GET on loopback.

## Work

- [x] Minimal proxy in `apps/proxy` or a throwaway `apps/spike`.
- [x] Local origin (`python -m http.server` or a tiny Blood origin).
- [x] Script: `curl`, `curl --http2`, large body, refused upstream.
- [x] Write `docs/spike-http.md` with API choices, limits (`max_head`, timeouts), and benchmark numbers.
- [x] List blockers (IPv6 dual-stack, TLS 1.2, H2 streaming reverse proxy, client default `allow_private_ips`).

## Acceptance

- Spike note exists and names go / no-go for Phase 1.
- If streaming reverse proxy cannot be built on current `pkg/http`, stop and record the missing API before T03.

## Out of scope

Admin UI, SQLite, ACME, HTTP/3.

## Spike result

Go for HTTP/1.1 Phase 1. HTTPS/H2 and WebSocket stay on T04/T05. See [docs/spike-http.md](../docs/spike-http.md).

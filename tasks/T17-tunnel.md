# T17 — Reverse tunnel

**Phase:** 7  
**Depends on:** T09  
**Rust sources:** `tunnel/`, `docs/tunnel.md`

## Goal

Sites can still target `http://127.0.0.1:<remote_port>` published by the existing tunnel.

## Decision (default)

Keep `pertisk-tunnel-server` and `pertisk-tunnel-client` as Rust binaries for the first Blood proxy release. The Blood proxy only needs to:

- Proxy to loopback upstreams (already required in T03).
- Optionally fetch `PERTISK_TUNNEL_STATUS_URL` for Admin → Tunnels.

## Work

- [x] Confirm loopback upstreams work.
- [x] `GET /api/tunnel/status` proxies the tunnel server status JSON.
- [x] Admin Tunnels page renders against Blood.
- [x] Document that tunnel packages stay on the current release train.

## Later rewrite (optional)

Blood `pkg/quic` can carry the tunnel protocol (`tunnel/proto`). That is a separate project: token auth, named tunnels, loopback binds, client reconnect. Do not block proxy cutover on it.

## Acceptance

- A site whose upstream is a tunnel loopback port serves the laptop origin through the Blood proxy.

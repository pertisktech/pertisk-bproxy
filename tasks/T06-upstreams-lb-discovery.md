# T06 — Upstreams, load balancing, discovery

**Phase:** 1  
**Depends on:** T03, T05  
**Rust sources:** `src/proxy_config.rs` (Backend, Upstream, algorithms), `src/edge/mod.rs`, `src/router.rs` (`parse_upstream`)

## Goal

Support the upstream URL schemes and balancing the current proxy exposes.

## Work

- [x] Schemes: `http://`, `https://`, bare `host:port`, `auto://`, `file://`, `consul://`.
- [x] Upstream TLS to origin (`https://`), including the current skip-verify behavior for known lab cases (tunnel/Proxmox). Write the exact rule.
- [x] `auto://` probes whether the origin speaks TLS.
- [x] `file://` serves a directory with path traversal blocked.
- [x] Multiple upstreams: round-robin first. Least-connections and IP-hash if they are actually selected in apply/runtime (config types exist; confirm live use before implementing).
- [x] Weights.
- [x] Optional health check path + interval; skip unhealthy members.
- [x] Consul poller for `consul://service` using the Consul HTTP API.
- [x] Connection pool with idle limits (`pool` package if it fits).

## Acceptance

- [x] Two origins behind one backend split requests under round-robin.
- [x] `file:///tmp/www` serves `index.html` and refuses `../`.
- [x] Consul stub (or real agent) updates the live set after reload.

## Defer

H3 to origin. Current H3 path still talks HTTP to origins via `reqwest`.

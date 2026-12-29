# T20 — Cutover

**Phase:** 9  
**Depends on:** T10, T12, T13, T14, T18  
**Optional depends:** T15, T16, T17, T19 depending on the host

## Goal

Move a real host from Rust `pertisk-proxy` to the Blood binary with a tested rollback.

## Pre-flight

- [ ] Blood TLS risk accepted in writing for this environment, or the host stays staging-only.
- [ ] Backup SQLite, certs dir, and current systemd unit.
- [ ] Inventory: sites, TLS sources, DNS providers, tunnels, gRPC, H3 clients, Kubernetes.
- [ ] Confirm TLS 1.2-only clients are acceptable or provide a TLS 1.2 path.
- [ ] Benchmark Blood vs Rust on the same host (RPS, p99, RSS) for HTTP/1.1, HTTP/2, HTTP/3.

## Dual-run

- [ ] Run Blood on alternate ports with a copy of the DB.
- [ ] Replay access-log hosts through Blood.
- [ ] Admin UI against Blood management port.

## Switch

- [ ] Stop Rust, start Blood on `:80` / `:443` / `:9080`.
- [ ] Watch error rate, 502s, cert handshake failures, ACME renewals.
- [ ] Keep the Rust package installed for rollback.

## Rollback

- [ ] Stop Blood, start Rust, restore SQLite backup if Blood wrote the DB.

## Done when

- [ ] Production (or agreed staging) traffic has run on Blood for the soak window you choose.
- [ ] Admin login, site edit, cert serve, and health checks succeed.
- [ ] Runbook updated with Blood service name, log path, and rollback command.

# pertisk-b-proxy migration tasks

Target: rewrite [pertisk-proxy](/Users/dotnetnat/projects/pertisk-tech/pertisk-proxy) (Rust + Pingora) as a Blood reverse proxy in this repo.

Status of this folder: T00–T19 are done. HTTPS origins verify against system roots; Blood has no skip-verify switch. Management `/api/ws` upgrades on the admin listener. T18 `get.sh` waits for T20. T19 skipped Scylla because the lab host is SQLite-only. T20 lab backup, inventory, dual-run, and runbook are in [docs/cutover.md](../docs/cutover.md). T20 stays open until written TLS-risk acceptance, a TLS 1.2 decision, soak, and a Rust rollback path. Tunnel packages stay on the Rust release train.

## Read first

| File | Purpose |
|------|---------|
| [00-review-summary.md](00-review-summary.md) | Current system review, Blood fit, go / no-go |
| [01-migration-plan.md](01-migration-plan.md) | Phased plan, scope cuts, compatibility contracts |
| [02-architecture.md](02-architecture.md) | Target workspace layout and request path |
| [PROGRESS.md](PROGRESS.md) | Checklist of every task |

## Implementation tasks

Do these in order unless a task says it can run in parallel.

| ID | File | Phase |
|----|------|-------|
| T00 | [T00-workspace-bootstrap.md](T00-workspace-bootstrap.md) | 0 Spike |
| T01 | [T01-capability-spike.md](T01-capability-spike.md) | 0 Spike |
| T02 | [T02-config-and-router.md](T02-config-and-router.md) | 1 Data plane |
| T03 | [T03-http1-reverse-proxy.md](T03-http1-reverse-proxy.md) | 1 Data plane |
| T04 | [T04-websocket-streaming.md](T04-websocket-streaming.md) | 1 Data plane |
| T05 | [T05-tls-sni-http2.md](T05-tls-sni-http2.md) | 1 Data plane |
| T06 | [T06-upstreams-lb-discovery.md](T06-upstreams-lb-discovery.md) | 1 Data plane |
| T07 | [T07-metrics-health-logs.md](T07-metrics-health-logs.md) | 1 Data plane |
| T08 | [T08-sqlite-store.md](T08-sqlite-store.md) | 2 Control plane |
| T09 | [T09-admin-api.md](T09-admin-api.md) | 2 Control plane |
| T10 | [T10-keep-react-admin.md](T10-keep-react-admin.md) | 2 Control plane |
| T11 | [T11-edge-auth-rate-cache.md](T11-edge-auth-rate-cache.md) | 3 Edge |
| T12 | [T12-geoip-waf-bot-captcha.md](T12-geoip-waf-bot-captcha.md) | 3 Edge |
| T13 | [T13-acme.md](T13-acme.md) | 4 TLS automation |
| T14 | [T14-http3.md](T14-http3.md) | 5 HTTP/3 |
| T15 | [T15-grpc-passthrough.md](T15-grpc-passthrough.md) | 5 Protocols |
| T16 | [T16-ingress-controller.md](T16-ingress-controller.md) | 6 Kubernetes |
| T17 | [T17-tunnel.md](T17-tunnel.md) | 7 Adjacent |
| T18 | [T18-packaging-helm-docker.md](T18-packaging-helm-docker.md) | 8 Ship |
| T19 | [T19-optional-scylla-smtp-s3.md](T19-optional-scylla-smtp-s3.md) | 8 Optional |
| T20 | [T20-cutover.md](T20-cutover.md) | 9 Cutover |

## Source of truth

- Rust proxy: `/Users/dotnetnat/projects/pertisk-tech/pertisk-proxy`
- Blood toolchain: `blood 0.0.26`
- Keep the Rust binary in production until [T20-cutover.md](T20-cutover.md) passes.

## Conventions

- One task file = one reviewable slice of work.
- Mark boxes in the task file and in `PROGRESS.md`.
- Keep management API JSON and SQLite schema compatible with the React admin unless a task records a break.
- Blood TLS and crypto are pre-alpha and unaudited. Lab and staging only until a later security review.

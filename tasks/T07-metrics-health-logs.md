# T07 — Metrics, health, access logs

**Phase:** 1  
**Depends on:** T03  
**Rust sources:** `src/health.rs`, `src/metrics.rs`, `src/access_log.rs`, `src/log.rs`, `src/logging.rs`

## Goal

Operators can probe, scrape, and read recent requests.

## Work

- [x] Data-plane health paths: `/healthz`, `/readyz`, `/health`, `/live`, `/ready`, `/api/health` (JSON body where Rust returns JSON). Skip warehouse logging for probes.
- [x] In-memory log ring (Rust default 10_000 entries) with the same JSON fields the admin Logs page expects.
- [x] Access log line: time, client IP, host, method, path, status, bytes, duration, upstream.
- [x] Prometheus text on a metrics listen address (`pkg/metrics`). Keep `pertisk_http_requests_total`, `pertisk_https_requests_total`, `pertisk_h2_requests_total`, `pertisk_upstream_errors_total`, bytes counters. Add H3/gRPC/WAF series when those features land.
- [x] Structured process logs via `pkg/log`.
- [x] Graceful drain on SIGINT/SIGTERM (`http.serve_on_signals` or equivalent), with a grace period.

## Acceptance

- [x] `curl /healthz` is 200 without a configured site.
- [x] `curl /metrics` includes `pertisk_http_requests_total` after traffic.
- [x] Admin-shaped `/api/logs` can be stubbed until T09, but the ring API exists in-process.

## Notes

- Socket peer IP is still unavailable, so the access-log client field uses `X-Forwarded-For` or `-`.
- `/api/logs` stays stubbed until T09. `bp.proxy.logs_json` is the in-process ring API.
- See [docs/metrics.md](../docs/metrics.md).

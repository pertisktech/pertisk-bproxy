# Metrics, health, and access logs

Blood toolchain 0.0.26. Lab only.

## Health

The data plane answers GET/HEAD probes without a configured site:

| Path | Body |
| --- | --- |
| `/healthz`, `/readyz` | `ok` |
| `/api/health`, `/health`, `/live`, `/ready` | `{"status":"ok"}` |

Probes increment Prometheus counters and skip the access-log ring.

## Metrics

`PERTISK_METRICS_ENABLED` defaults to on. `PERTISK_METRICS_ADDR` defaults to `0.0.0.0:9990` and serves `/metrics` plus `/health`. The public data plane forwards `/metrics` to the matched site so a hard refresh of the admin Metrics page returns the SPA.

Series include `pertisk_http_requests_total`, `pertisk_https_requests_total`, `pertisk_h2_requests_total`, `pertisk_h3_requests_total`, `pertisk_site_h3_requests_total`, `pertisk_upstream_errors_total`, the bytes counters, the edge counters `pertisk_auth_failures_total`, `pertisk_rate_limited_total`, `pertisk_cache_hits_total`, and `pertisk_cache_misses_total`, and the security counters `pertisk_geoip_blocked_total`, `pertisk_waf_blocked_total`, `pertisk_waf_logged_total`, `pertisk_bot_challenged_total`, `pertisk_bot_blocked_total`, `pertisk_captcha_passed_total`, and `pertisk_captcha_failed_total`. H2 stays zero while Blood `run_tls` speaks HTTP/1.1 only.

If the metrics port is taken, the proxy logs a warning and keeps serving.

## Access logs

Stdout line: time, client IP, host, method, path, status, bytes, duration, upstream.

Socket peer IP is not on Blood `RequestMeta` yet. The client field uses the first `X-Forwarded-For` hop, or `-`.

The in-process ring keeps 10_000 admin-shaped entries (`bp.proxy.logs_json`). `/api/logs` lands with the admin API in T09.

## Drain

SIGINT/SIGTERM starts a drain. `PERTISK_GRACE_PERIOD_SECONDS` defaults to 15.

# T11 — Edge auth, rate limits, cache

**Phase:** 3  
**Depends on:** T03, T09  
**Rust sources:** `src/edge/mod.rs`

## Goal

Match per-route auth, rate limits, and the in-memory GET cache.

## Work

- [x] Route auth: `basic`, `api_key`, `jwt`, `forward`.
- [x] `POST /api/jwt` mints HS256 when the secret matches global or route secret.
- [x] Clients send `Authorization: Bearer` or `?pertisk_token=`.
- [x] `rate_limit_rps` and `x4xx_limit_rps` per client IP + host (`ratelimit` package).
- [x] Global `cache_size_mb` / `cache_ttl_secs`; per-path `cache: false` bypass.
- [x] Security headers: global and per-site maps.
- [x] Traefik-style middlewares already on routes: strip prefix, request headers, response headers.
- [x] Metrics for auth failures, rate-limit hits, cache hit/miss.

## Acceptance

- Unauthenticated request to a `basic` route gets 401.
- Burst above `rate_limit_rps` gets 429.
- Second identical GET can be served from cache when enabled.

## Notes

Lab smoke on spare ports: unauthenticated basic → 401, second request with `rate_limit_rps: 1` → 429, second identical GET → `X-Cache: HIT`. Socket peer IP is still missing from Blood `RequestMeta`, so rate-limit identity uses `X-Forwarded-For` or `-`. Forward auth currently speaks HTTP to the verify URL. JWT HMAC is unaudited Blood crypto.


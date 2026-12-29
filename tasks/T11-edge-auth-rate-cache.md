# T11 — Edge auth, rate limits, cache

**Phase:** 3  
**Depends on:** T03, T09  
**Rust sources:** `src/edge/mod.rs`

## Goal

Match per-route auth, rate limits, and the in-memory GET cache.

## Work

- [ ] Route auth: `basic`, `api_key`, `jwt`, `forward`.
- [ ] `POST /api/jwt` mints HS256 when the secret matches global or route secret.
- [ ] Clients send `Authorization: Bearer` or `?pertisk_token=`.
- [ ] `rate_limit_rps` and `x4xx_limit_rps` per client IP + host (`ratelimit` package).
- [ ] Global `cache_size_mb` / `cache_ttl_secs`; per-path `cache: false` bypass.
- [ ] Security headers: global and per-site maps.
- [ ] Traefik-style middlewares already on routes: strip prefix, request headers, response headers.
- [ ] Metrics for auth failures, rate-limit hits, cache hit/miss.

## Acceptance

- Unauthenticated request to a `basic` route gets 401.
- Burst above `rate_limit_rps` gets 429.
- Second identical GET can be served from cache when enabled.

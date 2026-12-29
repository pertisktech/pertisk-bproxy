# Edge auth, rate limits, and cache

Blood toolchain 0.0.26. Lab only. JWT HMAC uses `std.crypto`, which is pre-alpha and unaudited.

## Auth

A site path can set `auth` to `basic`, `api_key`, `jwt`, or `forward`.

- Basic: `Authorization: Basic …`. Failure is `401` with `WWW-Authenticate: Basic realm="pertisk"`.
- API key: `x-api-key`.
- JWT HS256: `Authorization: Bearer` or `?pertisk_token=` / `?araleztoken=`.
- Forward: GET the configured URL with `X-Forwarded-Host`, `X-Forwarded-Uri`, and the inbound `Authorization`. HTTP origins only, 2s timeout. `2xx` allows the request.

`POST /api/jwt` on the management API is public. The body is `{secret, owner, valid}`. The secret must match the global `jwt_secret` or a route JWT secret. Default owner is `pertisk`, default validity 10 minutes.

## Rate limits

`rate_limit_rps` and `x4xx_limit_rps` are keyed by client IP + host. The limiter is the Blood `ratelimit` token bucket (`rps` tokens per second, burst `rps`). A blocked request returns `429` and `Retry-After: 1`.

Socket peer IP is not on Blood `RequestMeta` yet. The client key uses the first `X-Forwarded-For` hop, or `-`.

## Cache

Set global `cache_size_mb` above `0` to enable the in-memory GET cache. Default TTL is `cache_ttl_secs` 60. A path can set `cache: false`. Routes with auth skip the cache. Entries larger than 1MB, `Cache-Control: no-store` / `private`, and non-2xx responses are not stored. A hit returns `X-Cache: HIT`.

## Headers and middlewares

When the routes document omits `security_headers`, the proxy applies the Rust default set (HSTS, nosniff, SAMEORIGIN, Referrer-Policy, Permissions-Policy, CSP). A site map replaces that set; an empty map clears it.

Legacy `routes:` entries accept Traefik-style `stripPrefix`, `requestHeaders`, and `responseHeaders` middlewares.

## Metrics

`pertisk_auth_failures_total`, `pertisk_rate_limited_total`, `pertisk_cache_hits_total`, and `pertisk_cache_misses_total`.

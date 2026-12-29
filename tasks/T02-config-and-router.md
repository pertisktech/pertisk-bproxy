# T02 — Config and router

**Phase:** 1  
**Depends on:** T01  
**Rust sources:** `src/proxy_config.rs`, `src/router.rs`, `src/routes_config.rs`, `src/proxy/apply.rs`, `src/deny.rs`

## Goal

Load routes and match `Host` + path the same way the Rust proxy does.

## Work

- [x] Types: site, backend, upstream, path rewrite, path match (`Exact`, `Prefix`, `ImplementationSpecific`).
- [x] Load YAML and JSON (`yaml` + `std.json`). Accept the current `routes:` list form and the richer sites/backends document.
- [x] Normalize hosts to lowercase; strip ports for matching.
- [x] Match order: exact host, longest `*.suffix` wildcard, `*` catch-all.
- [x] Path match: exact, prefix, longest prefix first.
- [x] Per-path upstream override and rewrite target.
- [x] Default deny unknown hosts: HTTP 404, HTTPS 421 (`PERTISK_DEFAULT_DENY`).
- [x] Hot reload from `ROUTES_WATCH` using `watch` or periodic stat.
- [x] Unit tests for wildcard, prefix vs exact, empty host, IPv6 Host header.

## Acceptance

- Golden files exported from a Rust `routes.yaml` and a SQLite config JSON both load.
- Table-driven tests cover the cases in `src/router.rs` tests.

## Compatibility

Keep field names from the Rust serde model so Admin `PUT /api/config` can reuse the same JSON later.

## Notes

HTTPS 421 waits on the TLS listener (T05). HTTP unknown hosts return 404. SQLite JSON golden files land with T08. `ROUTES_WATCH` defaults on and reloads by polling file mtime every 500 ms.

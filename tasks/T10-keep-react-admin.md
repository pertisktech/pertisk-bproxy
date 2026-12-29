# T10 — Keep the React admin

**Phase:** 2  
**Depends on:** T09  
**Rust sources:** `admin/`, `src/api/mod.rs` (`admin_spa_fallback`, `resolve_admin_dist`)

## Goal

Operators use the existing UI against the Blood process. No Blood UI rewrite.

## Work

- [x] Copy or vendor `admin/` from the Rust repo (or git subtree). Keep pnpm + Vite.
- [x] `pnpm build` produces `admin/dist`.
- [x] Blood management server serves those static files and SPA fallback.
- [x] Dev: Vite on its usual port, API proxy to Blood `:9080`.
- [x] Walk every route in `admin/src/routes/`: Login, Dashboard, Sites, Certificates, DnsProviders, AccessLists, WafPolicies, Logs, Metrics, Settings, Backup, RouteMap, Tunnels, K8sSites, Gateways, Profile.
- [x] Record which pages work, which show empty/501, which error. Fix API gaps that block Sites + Certificates + Login + Logs.

## Walk (lab, proxy mode)

| Route | Result |
|---|---|
| Login | Works. `admin` / `admin`. |
| Dashboard | Works. Site and route counts match live config. |
| Sites | Works. Lists YAML-converted sites; add site swaps the data plane. |
| Certificates | Works. Empty list until certs are imported. |
| DnsProviders | Empty list. Create/update still 404 until T13. |
| AccessLists | Empty list. Create/update still 404 until T12. |
| WafPolicies | Empty list. Create/update still 404 until T12. |
| Logs | Works. HTTP entries from the data plane. |
| Metrics | Works. Protocol totals; per-site map is empty. |
| Settings | Works. Performance tab reports no live tuning. |
| Backup | Page renders. Export/restore/S3 return 501. |
| RouteMap | Works. Shows current sites and backends. |
| Tunnels | Empty/offline status. T17. |
| K8sSites | Redirects to `/sites` in proxy mode. T16. |
| Gateways | Redirects to `/sites` in proxy mode. T16. |
| Profile | Works. Password change form. |

## Acceptance

- Browser: login, list sites, add a site, see it on the data plane.
- Pages that depend on later tasks (K8s, Tunnels, Backup S3) may show a clear empty or “not available” state instead of a crash.

## Verify

This is UI work. Exercise the flow in a browser before marking done: login, sites create/edit, certificates list, logs view.

# T10 — Keep the React admin

**Phase:** 2  
**Depends on:** T09  
**Rust sources:** `admin/`, `src/api/mod.rs` (`admin_spa_fallback`, `resolve_admin_dist`)

## Goal

Operators use the existing UI against the Blood process. No Blood UI rewrite.

## Work

- [ ] Copy or vendor `admin/` from the Rust repo (or git subtree). Keep pnpm + Vite.
- [ ] `pnpm build` produces `admin/dist`.
- [ ] Blood management server serves those static files and SPA fallback.
- [ ] Dev: Vite on its usual port, API proxy to Blood `:9080`.
- [ ] Walk every route in `admin/src/routes/`: Login, Dashboard, Sites, Certificates, DnsProviders, AccessLists, WafPolicies, Logs, Metrics, Settings, Backup, RouteMap, Tunnels, K8sSites, Gateways, Profile.
- [ ] Record which pages work, which show empty/501, which error. Fix API gaps that block Sites + Certificates + Login + Logs.

## Acceptance

- Browser: login, list sites, add a site, see it on the data plane.
- Pages that depend on later tasks (K8s, Tunnels, Backup S3) may show a clear empty or “not available” state instead of a crash.

## Verify

This is UI work. Exercise the flow in a browser before marking done: login, sites create/edit, certificates list, logs view.

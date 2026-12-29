# T09 — Management API

**Phase:** 2  
**Depends on:** T07, T08  
**Rust sources:** `src/api/mod.rs`, `src/api/ws.rs`, `src/api/policies.rs`, `src/api/acme.rs`, `src/api/backup.rs`, `src/api/notifications.rs`, `src/api/kubernetes.rs`

## Goal

Serve the HTTP API the React admin already calls, on `PERTISK_MANAGEMENT_ADDR`.

## MVP endpoints (required for T10)

Public:

- `GET /api/health`, `GET /api/version`
- `GET /api/auth/config`, `POST /api/auth/login`, `GET /api/auth/check`
- `GET /healthz`, `GET /readyz`

Protected:

- `GET/PUT /api/config`, `POST /api/reload`, `GET /api/routes`, `GET /api/tls`
- `GET /api/management`, `GET /api/metrics`, `GET /api/logs`
- `GET/POST /api/certificates`, `DELETE /api/certificates/{id}`
- `POST /api/auth/change-password`
- `GET/PUT /api/runtime-env`
- `GET/PUT /api/logging/settings`

## Later endpoints (same task or follow-ups)

- DNS providers CRUD + `/supported`
- Access lists and WAF policies
- Backup export/restore
- SMTP + S3 settings (can 501 until T19)
- `/api/ws` and `/api/live`
- `POST /api/jwt`
- ACME challenge `/.well-known/acme-challenge/{token}` on the **data plane** (needed in T13)
- Tunnel status proxy
- Kubernetes routes (T16)

## Work

- [ ] Session cookie compatible with the current admin (`admin/src/auth.ts` and API client).
- [ ] Auth middleware on protected routes.
- [ ] CORS behavior the Vite admin expects in dev (`admin_dev_origin`).
- [ ] SPA fallback for non-API paths.
- [ ] Apply `PUT /api/config` to the live router.
- [ ] Tests via `http.Call.Loopback` or a local listen.

## Acceptance

- `curl` login with `admin`/`admin` on a fresh DB returns a session the next request accepts.
- `PUT /api/config` changes a route and the data plane picks it up.

## Compatibility

Match status codes and JSON shapes from `admin/src/api/client.ts`. Diff that file against implemented routes before calling T09 done.

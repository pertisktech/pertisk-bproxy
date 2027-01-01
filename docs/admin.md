# Management API and React admin

Blood toolchain 0.0.29. `pkg/admin` serves the React admin HTTP API on `PERTISK_MANAGEMENT_ADDR` (default `[::]:9080`).

## Auth

The current admin stores a Bearer token in `localStorage` (`pertisk_token`). Login is `POST /api/auth/login` with `{username,password}` and returns `{token,username,expires_in}`. Protected routes expect `Authorization: Bearer <token>`. `GET /api/live` and `GET /api/ws` also accept `?token=` because EventSource and browser WebSocket cannot set headers.

Blood 0.0.29 has no bcrypt package. Verify and hash go through the system `htpasswd` (`-vb` / `-nbBC 12`). Fresh databases still seed `admin` / `admin` with the Rust `$2y$12$` hash.

Sessions live in SQLite. TTL is `PERTISK_SESSION_TTL_SECS` (default 86400).

`POST /api/jwt` is public. `{secret, owner, valid}` mints an HS256 token when `secret` matches the global `jwt_secret` or a route JWT secret. Edge notes: [edge.md](edge.md).

## Config

`PUT /api/config` saves JSON under `proxy_config.current` and swaps the live route table. File watching stops after an admin PUT so the data plane keeps the new routes.

`GET /api/config` returns the React `sites` / `backends` / `tls` document. Legacy YAML `routes:` files are converted so the Sites page can list them. TLS rows include `expires_at` from the matching certificate so the UI can show Online instead of Pending.

`GET /api/version` and `/api/management` report `PERTISK_VERSION` when set, otherwise `0.1.0`. The RPM unit stamps that env from the package `VERSION`. `/api/management` also reports hostname, OS, CPU, memory, disk, PID, and host addresses for the dashboard Host system panel.

Database path: `PERTISK_DB_PATH`, default `./data/proxy.sqlite`.

## CORS and SPA

CORS allows `*` with `Authorization` and `Content-Type`. `PERTISK_ADMIN_UI_DEV_ORIGIN` redirects non-API GETs to the Vite origin.

Build the UI:

```sh
cd admin && pnpm install && pnpm build
```

The management server then serves `PERTISK_ADMIN_DIST`, else `admin/dist`, else `/usr/share/pertisk-bproxy/admin/dist`, else `/usr/share/pertisk-b-proxy/admin/dist`, else `/usr/share/pertisk-proxy/admin/dist`. Static files are read as bytes so PNG and ICO assets keep their MIME types. Unknown non-API paths fall back to `index.html`.

Vite stays on `:5173` and proxies `/api`, `/live`, `/ready`, `/healthz`, and `/readyz` to `API_PROXY_TARGET` or `http://127.0.0.1:9080`.

## Later APIs

`/api/access-lists` and `/api/waf-policies` persist named GeoIP and WAF policies in the stored config JSON. `/api/dns-providers` stores DNS-01 credentials for ACME. `PUT /api/config` kicks Auto-SSL. `GET /api/tunnel/status` fetches `PERTISK_TUNNEL_STATUS_URL` (default `http://127.0.0.1:7700/status`) with a 3s timeout and returns the tunnel server JSON, or `502` `{ "error": "..." }` when that URL is down. `GET /api/live` streams `text/event-stream` snapshots for `channels=config,management,metrics,...` and keeps the connection open with a 15s heartbeat. The React admin prefers SSE. `GET /api/ws` upgrades to a management WebSocket: JSON `{op:"subscribe"|"unsubscribe",channels:[...]}` and `{op:"logs_filter",...}`, then `{channel,data}` snapshots on the same 3s/5s/10s intervals. SSE and WebSocket share a 64-connection live cap. Loopback tests without an upgrade still get `400 websocket upgrade required`.

Backup: `GET /api/backup/export` downloads a JSON attachment with `config`, `certificates`, and `dns_providers` (names only). `POST /api/backup/restore` takes `{data, merge}`. S3 settings are `GET/PUT /api/backup/s3`; `POST /api/backup/s3/test` lists one object; `POST /api/backup/export-s3` PUTs the export with SigV4. SMTP settings are `GET/PUT /api/notifications/smtp`; test and HTML preview are `POST /api/notifications/smtp/test` and `GET /api/notifications/smtp/preview`. Login, failed login, and password-change alerts send when SMTP is enabled. Scylla is not used: this install stays SQLite. GeoIP, WAF, bot, and captcha notes: [security.md](security.md). ACME notes: [tls.md](tls.md). Tunnel notes: [tunnel.md](tunnel.md).

## Lab bcrypt

`htpasswd` must be on the host (`/usr/sbin/htpasswd` on macOS). This is a lab stand-in until a Blood bcrypt exists.

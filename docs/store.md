# SQLite admin store

Blood toolchain 0.0.26. `pkg/store` opens the same `proxy.sqlite` schema as the Rust proxy.

## Password hashing

Blood 0.0.26 has no bcrypt package. The store keeps bcrypt hashes so existing admin users still log in. T09 verifies and hashes with host `htpasswd`. An empty user table is seeded with username `admin` and a `$2y$12$` hash of `admin`.

## Files

- Database: `PERTISK_DB_PATH`, default `./data/proxy.sqlite`.
- Certificates: `{db_dir}/certs/{id}.pem` and `{id}.key`.
- ACME account key: `{db_dir}/acme/account.hex` (staging) and `{db_dir}/acme/account-prod.hex` (production).
- Config JSON lives in `proxy_config` under key `current`.
- Runtime env overrides live under key `runtime_env`.

Open applies `CREATE TABLE IF NOT EXISTS`, additive `ALTER TABLE` migrations (`certificates.expires_at`, SMTP notify flags, `dashboard_url`), and seeds SMTP/S3/logging rows. SMTP and S3 settings rows are readable and updatable; omitted `password` / `secret_access_key` keep the stored secret. Scylla is not implemented. Logging storage stays `sqlite` or `memory`.

`bsqlite` writer admission refuses auto-vacuum databases. The Rust proxy files use `auto_vacuum=0`.

## Dump

```sh
scripts/dump-store-config.sh data/proxy.sqlite
```

# SQLite admin store

Blood toolchain 0.0.26. `pkg/store` opens the same `proxy.sqlite` schema as the Rust proxy.

## Password hashing

Blood 0.0.26 has no bcrypt package. The store keeps bcrypt hashes so existing admin users still log in after T09 adds a verifier. An empty user table is seeded with username `admin` and a `$2y$12$` hash of `admin`.

## Files

- Database: `PERTISK_DB_PATH`, default `./data/proxy.sqlite` on non-Linux (wired in T09).
- Certificates: `{db_dir}/certs/{id}.pem` and `{id}.key`.
- Config JSON lives in `proxy_config` under key `current`.
- Runtime env overrides live under key `runtime_env`.

Open applies `CREATE TABLE IF NOT EXISTS`, additive `ALTER TABLE` migrations (`certificates.expires_at`, SMTP notify flags, `dashboard_url`), and seeds SMTP/S3/logging rows.

`bsqlite` writer admission refuses auto-vacuum databases. The Rust proxy files use `auto_vacuum=0`.

## Dump

```sh
scripts/dump-store-config.sh data/proxy.sqlite
```

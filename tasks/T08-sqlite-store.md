# T08 — SQLite store

**Phase:** 2  
**Depends on:** T02  
**Rust sources:** `src/db/mod.rs`, `src/db/schema.rs`, `src/runtime_env.rs`

## Goal

Open the existing admin SQLite file and read/write the same tables.

## Work

- [x] Create schema if missing: `proxy_config`, `dns_providers`, `users`, `sessions`, `certificates`, `smtp_settings`, `s3_settings`, `logging_settings`.
- [x] Apply the same additive migrations (`expires_at`, SMTP notify flags, `dashboard_url`).
- [x] Seed `admin` user on empty DB.
- [x] Decide password hashing (bcrypt FFI vs reset). Record the choice in this file when done.
- [x] Load/save `proxy_config` JSON under key `current`.
- [x] Certificate PEM rows + files under the certs dir next to the DB.
- [x] Sessions load/store with expiry.
- [x] Runtime env override allowlist (`PERTISK_*`) read/write.
- [x] Copy a real `data/proxy.sqlite` from the Rust tree (or a fixture) into tests.

## Acceptance

- [x] Blood process opens a SQLite file created by Rust and reads the current config JSON.
- [x] Saving config from Blood can be read back by a small dump tool.

## Password hashing

Keep bcrypt. Blood 0.0.26 has no bcrypt package, so T08 stores and seeds bcrypt hashes (`$2y$12$` for a new `admin` user) and leaves password verify to T09.

## Notes

- Tests copy `pkg/store/testdata/rust-proxy.sqlite` and, when present, the live Rust `data/proxy.sqlite` into a temp dir. Do not commit the live DB.
- `bsqlite` writer admission refuses auto-vacuum files. Rust `proxy.sqlite` uses `auto_vacuum=0`.
- Dump helper: `scripts/dump-store-config.sh`. See [docs/store.md](../docs/store.md).

## Out of scope

Scylla (`PERTISK_DB_BACKEND=scylla`). See T19.

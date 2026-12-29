# T08 — SQLite store

**Phase:** 2  
**Depends on:** T02  
**Rust sources:** `src/db/mod.rs`, `src/db/schema.rs`, `src/runtime_env.rs`

## Goal

Open the existing admin SQLite file and read/write the same tables.

## Work

- [ ] Create schema if missing: `proxy_config`, `dns_providers`, `users`, `sessions`, `certificates`, `smtp_settings`, `s3_settings`, `logging_settings`.
- [ ] Apply the same additive migrations (`expires_at`, SMTP notify flags, `dashboard_url`).
- [ ] Seed `admin` user on empty DB.
- [ ] Decide password hashing (bcrypt FFI vs reset). Record the choice in this file when done.
- [ ] Load/save `proxy_config` JSON under key `current`.
- [ ] Certificate PEM rows + files under the certs dir next to the DB.
- [ ] Sessions load/store with expiry.
- [ ] Runtime env override allowlist (`PERTISK_*`) read/write.
- [ ] Copy a real `data/proxy.sqlite` from the Rust tree (or a fixture) into tests.

## Acceptance

- Blood process opens a SQLite file created by Rust and reads the current config JSON.
- Saving config from Blood can be read back by a small dump tool.

## Out of scope

Scylla (`PERTISK_DB_BACKEND=scylla`). See T19.

# T19 — Optional Scylla, SMTP, S3

**Phase:** 8  
**Depends on:** T08, T09  
**Rust sources:** `src/db/scylla_*.rs`, `src/access_log_scylla.rs`, `src/email/*`, `src/storage/s3.rs`, `src/api/backup.rs`, `src/api/notifications.rs`

## Goal

Only if production still needs these. Default Blood install stays SQLite + memory logs + local backup.

## Scylla

- [ ] No Blood CQL driver. Options: FFI to a C/C++ driver, or keep Scylla behind a small sidecar.
- [ ] Admin config backend `PERTISK_DB_BACKEND=scylla`.
- [ ] Access-log warehouse with hourly buckets and TTL days.
- [ ] `migrate-sqlite-to-scylla` equivalent.

## SMTP

- [ ] Settings row already in SQLite.
- [ ] Send login / password-change mail. Blood has no SMTP package: raw SMTP over TLS or FFI.

## S3 backup

- [ ] Settings row already in SQLite.
- [ ] SigV4 signed PUT/GET via `http.Client`.
- [ ] Export/restore endpoints used by Admin → Backup.

## Acceptance

- SQLite-only deployments pass T20 without this task.
- If a current host uses Scylla logs, either this task is done or that host stays on Rust.

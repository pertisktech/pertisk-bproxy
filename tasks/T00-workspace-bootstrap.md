# T00 — Workspace bootstrap

**Phase:** 0  
**Depends on:** none  
**Parallel with:** none

## Goal

Turn this empty repo into a Blood workspace that builds, tests, and pins toolchain `0.0.26`.

## Work

- [ ] Add `workspace.blood` with `toolchain: "0.0.26"` and members `apps/*`, `pkg/*`.
- [ ] Create `apps/proxy` with a hello `main` that prints the binary name.
- [ ] Create empty library packages listed in [02-architecture.md](02-architecture.md) (`config`, `router`, `proxy`, …) with `package.blood` and a passing smoke test.
- [ ] Add `.gitignore` for Blood store dirs, `target/`, admin `node_modules`.
- [ ] Add `README.md` at repo root: what this is, how to `blood test`, pointer to `tasks/`.
- [ ] Document required host packages for later H3: `libngtcp2`, OpenSSL 3.5+ on macOS/Linux.
- [ ] Run `blood check && blood test && blood lint`.

## Acceptance

- `blood run apps/proxy` (or the member entry) exits 0.
- Workspace loads on Blood `0.0.26` with no extra global installs beyond the toolchain.

## Notes

Keep `admin/` out of the Blood workspace members. It stays a pnpm app.

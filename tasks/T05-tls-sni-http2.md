# T05 — TLS, SNI, HTTP/2

**Phase:** 1  
**Depends on:** T03  
**Rust sources:** `src/tls/store.rs`, `src/tls/sni.rs`, `src/tls/validate.rs`, `src/server.rs`, `src/edge/mod.rs` (TLS grade)

## Goal

Terminate HTTPS with per-host certificates and serve HTTP/1.1 and HTTP/2.

## Work

- [x] Load PEM cert + key; reject mismatched pairs (`validate_cert_pair`).
- [x] Cert store keyed by host, with wildcard names and a default/fallback identity.
- [x] SNI select; unknown SNI uses fallback or handshake fail (match current Rust behavior and write it down).
- [ ] ALPN `h2` and `http/1.1`. Blood `BoundServer.run_tls` accepts only `http/1.1`; see [docs/tls.md](../docs/tls.md).
- [x] HTTPS reverse proxy reuses the T03 engine.
- [x] Listen only when at least one cert or pending ACME exists (Rust `https_should_listen`), except ingress later always binds SNI. ACME pending bind is T13.
- [x] TLS grade `high` / `medium` / `unsafe` as far as Blood TLS allows. If Blood TLS cannot express the Rust cipher grades, document the actual suites.
- [x] Warn when cert SANs do not cover configured hosts.
- [x] Tests with `rcgen`-equivalent local certs (`openssl` or Blood cert helpers).

## Acceptance

- [x] `curl --resolve app.example.com:PORT:127.0.0.1 https://app.example.com:PORT/` succeeds with the matching cert.
- [ ] HTTP/2 is negotiated (`curl --http2 -v`). Server ALPN is `http/1.1`; curl falls back to HTTP/1.1.
- [x] Two hosts with two certs on one port both work.

SNI notes: host-mapped stores fail unknown SNI (`unrecognized_name`). Missing SNI uses the default identity. An env-only cert with no host map is served for every SNI, matching Rust `TlsSettings::intermediate`.

## Risks

- Blood TLS is TLS 1.3 only and unaudited.
- Encrypted PEM keys are rejected by `ServerIdentity.from_pem`.
- No OCSP/CRL, no client certificates.

# T13 — ACME

**Phase:** 4  
**Depends on:** T05, T08, T09  
**Rust sources:** `src/tls/acme.rs`, `src/tls/dns_01.rs`, `src/api/acme.rs`

## Goal

Issue and renew certificates from the admin UI.

## Work

- [x] ACME account + order against Let's Encrypt staging first (`PERTISK_ACME_STAGING`).
- [x] HTTP-01: store token, serve `/.well-known/acme-challenge/{token}` on port 80.
- [x] Persist cert + key into the certificates table and SNI store without restart.
- [x] Auto-SSL startup passes (Rust waits 3s then retries at 120s).
- [x] Renewal before expiry.
- [x] DNS-01 Cloudflare (TXT `_acme-challenge`).
- [x] Remaining providers after Cloudflare: DigitalOcean, Route53, GoDaddy, Linode, Hetzner, DuckDNS, Namecheap, OVH, Google, Azure, Gandi.
- [x] Wildcard certs require DNS-01.

## Acceptance

- Staging HTTP-01 issues a cert for a host that points at the lab proxy.
- HTTPS request uses the new cert immediately after issuance.

Lab note: this Mac is not a public Let's Encrypt endpoint. HTTP-01 was smoked against `scripts/acme_mock.py` with `PERTISK_ACME_DIRECTORY`. Staging stays the default until T20.

## Notes

No Blood ACME package. Implement on `http.Client` + JOSE. Account keys and ACME crypto inherit the unaudited Blood crypto warning. Use staging until T20.

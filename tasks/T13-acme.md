# T13 — ACME

**Phase:** 4  
**Depends on:** T05, T08, T09  
**Rust sources:** `src/tls/acme.rs`, `src/tls/dns_01.rs`, `src/api/acme.rs`

## Goal

Issue and renew certificates from the admin UI.

## Work

- [ ] ACME account + order against Let's Encrypt staging first (`PERTISK_ACME_STAGING`).
- [ ] HTTP-01: store token, serve `/.well-known/acme-challenge/{token}` on port 80.
- [ ] Persist cert + key into the certificates table and SNI store without restart.
- [ ] Auto-SSL startup passes (Rust waits 3s then retries at 120s).
- [ ] Renewal before expiry.
- [ ] DNS-01 Cloudflare (TXT `_acme-challenge`).
- [ ] Remaining providers after Cloudflare: DigitalOcean, Route53, GoDaddy, Linode, Hetzner, DuckDNS, Namecheap, OVH, Google, Azure, Gandi.
- [ ] Wildcard certs require DNS-01.

## Acceptance

- Staging HTTP-01 issues a cert for a host that points at the lab proxy.
- HTTPS request uses the new cert immediately after issuance.

## Notes

No Blood ACME package. Implement on `http.Client` + JOSE. Account keys and ACME crypto inherit the unaudited Blood crypto warning. Use staging until T20.

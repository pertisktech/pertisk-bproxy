# TLS, SNI, and HTTP/2

Blood toolchain 0.0.29. Lab only: Blood TLS and crypto are unaudited.

## Listen

HTTPS binds `LISTEN_HTTPS` (default `0.0.0.0:443`) when a readable identity exists:

- `tls:` file entries in `ROUTES_CONFIG`
- `TLS_CERT_PATH` + `TLS_KEY_PATH`
- PEM rows in the certificates table (uploaded or ACME)

`tls:` `source.type: acme` waits on HTTP and binds HTTPS after Auto-SSL writes the first cert. The HTTPS listener stays bound and swaps identities when `tls_generation` changes, so a new cert is served without dropping `:443` or a process restart. While no identity is loaded, stderr repeats `tls: waiting for certificate (...)`. Auto-SSL writes sweep, skip, obtain, and failure lines, including `certificate was not generated` when a pass cannot issue. Ingress always-on SNI bind is T16.

HTTP keeps listening on `LISTEN_HTTP`. HTTP-01 answers `GET /.well-known/acme-challenge/{token}` on that listener. The HTTPS reactor reuses the T03 reverse-proxy engine, writes the public `Host` on the origin hop, and sets `X-Forwarded-Proto: https`. Cleartext HTTP, HTTPS, HTTP/2, and HTTP/3 capture the socket peer and, when `forward_client_ip` is on, inject `X-Real-IP` and append that hop to `X-Forwarded-For`.

## Certificates

`tls.ServerIdentity.from_pem` loads the chain and key. Mismatched pairs fail with `KeyMismatch`. Encrypted PEM keys fail with `EncryptedKey`.

Lab certs in `pkg/tlsfront/testdata/` include RSA-2048 leaves (`CA:FALSE`, `serverAuth`) and a P-256 PKCS#8 pair used by ACME identities.

## ACME

Blood 0.0.29 has no ACME package. `bp.acme` talks to the directory with `http.Client` and ES256 JOSE. Staging is the default (`PERTISK_ACME_STAGING` unset or truthy). Override the directory with `PERTISK_ACME_DIRECTORY`. Production Let's Encrypt needs `PERTISK_ACME_STAGING=0`. The lab RPM sets that in `/etc/pertisk-bproxy/pertisk-bproxy.conf`.

Auto-SSL waits 3s after boot, retries at 120s, then runs on config kick or every 12h. HTTPS stays bound while Auto-SSL checks or skips a still-valid cert. A new or renewed PEM bumps `tls_generation` and reloads identities. Switching to production reissues when the stored leaf is a staging CA. Renewal drops ACME rows that expire within 30 days. Staging account keys live at `acme/account.hex`. Production uses `acme/account-prod.hex`.

HTTP-01 is the default challenge. Wildcards need DNS-01. DNS providers: Cloudflare, DigitalOcean, Route53, GoDaddy, Linode, Hetzner, DuckDNS, Namecheap, OVH, Google Cloud DNS, Azure, Gandi.

Lab mock (signs the proxy CSR after fetching HTTP-01):

```sh
ACME_HTTP01_BASE=http://127.0.0.1:18180 python3 scripts/acme_mock.py
LISTEN_HTTP=127.0.0.1:18180 LISTEN_HTTPS=127.0.0.1:18445 \
  PERTISK_ACME_DIRECTORY=http://127.0.0.1:14000/directory \
  ROUTES_CONFIG=examples/routes-acme.yaml ROUTES_WATCH=false ./bproxy
curl --resolve acme.example.com:18445:127.0.0.1 https://acme.example.com:18445/api/x -k
```

Account keys and JOSE inherit the unaudited Blood crypto warning.

## SNI

Matches current Rust behavior:

- Host-mapped `tls:` identities: exact name, then longest `*.suffix`. Unknown SNI fails with `unrecognized_name`. Missing SNI uses the default identity (first loaded file cert, or the env fallback when no file cert set a default).
- Env-only cert with no host map: the default cert is served for every SNI, matching Rust `TlsSettings::intermediate`.

Blood TLS prefers an exact name over a wildcard. Wildcard identities are ordered by the store; lookups in `bp.tlsfront.lookup_sni` pick the longest suffix.

## ALPN and HTTP/2

HTTPS terminates TLS 1.3 with ALPN `h2` and `http/1.1`. `h2` serves HTTP/2, including native gRPC trailers. `http/1.1` serves the admin UI, EventSource, and gRPC-Web.

`curl --http2` negotiates `h2`. HTTP/3 still rejects native gRPC.

## Suites

Blood TLS 1.3 suites, all grades:

- `TLS_AES_128_GCM_SHA256`
- `TLS_AES_256_GCM_SHA384`
- `TLS_CHACHA20_POLY1305_SHA256`

Rust `tls_grade` `high` / `medium` / `unsafe` cannot change that list. TLS 1.2 is unavailable.

## Lab

```sh
blood build bproxy.main
python3 scripts/origin.py &
LISTEN_HTTP=127.0.0.1:18092 LISTEN_HTTPS=127.0.0.1:18444 \
  ROUTES_CONFIG=examples/routes-tls.yaml ROUTES_WATCH=false ./bproxy
curl -k --resolve app.example.com:18444:127.0.0.1 https://app.example.com:18444/api/x
curl -k --http2 --resolve app.example.com:18444:127.0.0.1 https://app.example.com:18444/api/x
curl -k --resolve other.example.com:18444:127.0.0.1 https://other.example.com:18444/api/y
```

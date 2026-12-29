# TLS, SNI, and HTTP/2

Blood toolchain 0.0.26. Lab only: Blood TLS and crypto are unaudited.

## Listen

HTTPS binds `LISTEN_HTTPS` (default `0.0.0.0:443`) only when at least one readable file cert exists:

- `tls:` file entries in `ROUTES_CONFIG`
- or `TLS_CERT_PATH` + `TLS_KEY_PATH`

Pending ACME does not bind yet (T13). Ingress always-on SNI bind is T16.

HTTP keeps listening on `LISTEN_HTTP`. The HTTPS reactor reuses the T03 reverse-proxy engine and sets `X-Forwarded-Proto: https`.

## Certificates

`tls.ServerIdentity.from_pem` loads the chain and key. Mismatched pairs fail with `KeyMismatch`. Encrypted PEM keys fail with `EncryptedKey`.

Lab certs in `pkg/tlsfront/testdata/` are RSA-2048 leaves (`CA:FALSE`, `serverAuth`). Blood rejected the LibreSSL P-256 certs generated on this machine (`UnsupportedKey`).

## SNI

Matches current Rust behavior:

- Host-mapped `tls:` identities: exact name, then longest `*.suffix`. Unknown SNI fails with `unrecognized_name`. Missing SNI uses the default identity (first loaded file cert, or the env fallback when no file cert set a default).
- Env-only cert with no host map: the default cert is served for every SNI, matching Rust `TlsSettings::intermediate`.

Blood TLS prefers an exact name over a wildcard. Wildcard identities are ordered by the store; lookups in `bp.tlsfront.lookup_sni` pick the longest suffix.

## ALPN and HTTP/2

`http.BoundServer.run_tls` speaks HTTP/1.1 over TLS 1.3. Negotiated ALPN other than none or `http/1.1` fails closed. This proxy advertises `http/1.1` only.

`curl --http2` offers `h2,http/1.1` and falls back to HTTP/1.1. HTTP/2 reverse proxy stays open until the Blood TLS server accepts `h2`.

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
curl -k --resolve other.example.com:18444:127.0.0.1 https://other.example.com:18444/api/y
```

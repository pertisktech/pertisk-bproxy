# T12 — GeoIP, WAF, bot, captcha

**Phase:** 3  
**Depends on:** T11  
**Rust sources:** `src/geoip.rs`, `src/security/*`, `docs/geoip-asn.md`

## Goal

Same edge filter order as production: GeoIP → captcha endpoints → WAF → bot → challenge/block.

## Work

- [x] Load MaxMind country MMDB. Blood has no MMDB package: FFI to `libmaxminddb` or a documented pure parser.
- [x] ASN: MaxMind MMDB or iptoasn `ip2asn-combined.tsv`.
- [x] Policy: allow/deny countries and ASNs; named access lists.
- [x] WAF builtin rules (path traversal, null byte, union select, `' or `, `<script`) plus custom rules and named policies.
- [x] Bot score from UA, headers, and per-IP rate; challenge vs block thresholds.
- [x] Captcha page at `/.pertisk/captcha`, signed pass cookie, optional IP bind.
- [x] Ingress annotation mapping can wait for T16; proxy-mode Admin Advanced fields cannot.
- [x] Metrics: `pertisk_geoip_blocked_total`, `pertisk_waf_*`, `pertisk_bot_*`, `pertisk_captcha_*`.

## Acceptance

- Deny country returns 403 and increments the GeoIP counter.
- Builtin WAF blocks `../` in the path.
- Captcha success sets a cookie and the next request passes.

## Notes

Lab smoke on spare ports: deny `US` for `X-Forwarded-For: 8.8.8.8` → 403 and `pertisk_geoip_blocked_total`, `GET /foo/../bar` → 403 `waf-block`, captcha verify → cookie then 200. Blood HTTP treats raw `../` paths as unmatched, so T12 still evaluates WAF on those requests. Country/ASN load a documented MMDB subset plus TSV. Captcha HMAC is unaudited Blood crypto. Client IP still uses `X-Forwarded-For` or `-`.

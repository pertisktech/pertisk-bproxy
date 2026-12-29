# T12 — GeoIP, WAF, bot, captcha

**Phase:** 3  
**Depends on:** T11  
**Rust sources:** `src/geoip.rs`, `src/security/*`, `docs/geoip-asn.md`

## Goal

Same edge filter order as production: GeoIP → captcha endpoints → WAF → bot → challenge/block.

## Work

- [ ] Load MaxMind country MMDB. Blood has no MMDB package: FFI to `libmaxminddb` or a documented pure parser.
- [ ] ASN: MaxMind MMDB or iptoasn `ip2asn-combined.tsv`.
- [ ] Policy: allow/deny countries and ASNs; named access lists.
- [ ] WAF builtin rules (path traversal, null byte, union select, `' or `, `<script`) plus custom rules and named policies.
- [ ] Bot score from UA, headers, and per-IP rate; challenge vs block thresholds.
- [ ] Captcha page at `/.pertisk/captcha`, signed pass cookie, optional IP bind.
- [ ] Ingress annotation mapping can wait for T16; proxy-mode Admin Advanced fields cannot.
- [ ] Metrics: `pertisk_geoip_blocked_total`, `pertisk_waf_*`, `pertisk_bot_*`, `pertisk_captcha_*`.

## Acceptance

- Deny country returns 403 and increments the GeoIP counter.
- Builtin WAF blocks `../` in the path.
- Captcha success sets a cookie and the next request passes.

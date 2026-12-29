# GeoIP, WAF, bot, and captcha

Blood toolchain 0.0.26. Lab only. Captcha HMAC uses `std.crypto`, which is pre-alpha and unaudited.

## Filter order

After a route match, and before T11 rate limits and auth:

1. GeoIP allow/deny
2. Captcha paths `/.pertisk/captcha` and `/.pertisk/captcha/verify`
3. WAF
4. Bot score, then challenge or block

## GeoIP

Country data is MaxMind MMDB or a TSV of `start_ip`, `end_ip`, `country`. ASN data is MaxMind MMDB or iptoasn `ip2asn-combined.tsv`.

| Env | Role |
| --- | --- |
| `PERTISK_GEOIP_COUNTRY_DB` | Country MMDB or TSV |
| `PERTISK_GEOIP_ASN_DB` | ASN MMDB or TSV |

Default search paths include `/var/lib/pertisk-bproxy/geoip/`, `/var/lib/pertisk-b-proxy/geoip/`, `/var/lib/pertisk-proxy/geoip/`, and `/usr/share/GeoIP/`.

Private and missing-DB lookups fail open. Socket peer IP is not on Blood `RequestMeta` yet, so the client key uses the first `X-Forwarded-For` hop, or `-`. A deny returns `403` with `X-Pertisk-Block: geoip-country` or `geoip-asn`.

Site `geoip` or a named `access_list_id` supplies the policy. Admin CRUD lives at `/api/access-lists`.

## WAF

Built-in signatures: `../`, `..%2f`, `%00` in path or query, `union select`, `' or `, and `<script`. Custom rules match path, query, or User-Agent. Named policies live at `/api/waf-policies` and attach with `waf_policy_id`.

A block returns `403` with `X-Pertisk-Block: waf-block`.

## Bot and captcha

Missing User-Agent scores 45. Automation User-Agents score 30. Short User-Agent scores 15. Missing Accept scores 15. Missing Accept-Language scores 10. Rate over `rate_limit_per_min` adds 25 plus at most 40. Default challenge score is 40. Default block score is 80.

Captcha is a signed math form. Success sets `pertisk_captcha=v1.<exp>.<ip_tag>.<sig>`. Set `PERTISK_CAPTCHA_SECRET` (or `PERTISK_AUTH_SIGNING_SECRET`) so cookies survive restart.

## Metrics

`pertisk_geoip_blocked_total`, `pertisk_waf_blocked_total`, `pertisk_waf_logged_total`, `pertisk_bot_challenged_total`, `pertisk_bot_blocked_total`, `pertisk_captcha_passed_total`, and `pertisk_captcha_failed_total`.

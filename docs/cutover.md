# Cutover runbook

Blood toolchain 0.0.26. Blood TLS, QUIC, and crypto are pre-alpha and unaudited. Lab host `10.1.1.78` (`pertisk-blood`) already runs `pertisk-bproxy`. Production cutover of a Rust host stays blocked until Blood TLS risk is accepted in writing for that environment.

## Service names

| Item | Blood lab | Rust (rollback target) |
|---|---|---|
| Package | `pertisk-bproxy` | `pertisk-proxy` |
| Unit | `pertisk-bproxy.service` | `pertisk-proxy.service` |
| Binary | `/usr/bin/pertisk-bproxy` | `/usr/bin/pertisk-proxy` |
| Config | `/etc/pertisk-bproxy/pertisk-bproxy.conf` | `/etc/pertisk-proxy/pertisk-proxy.conf` |
| Data | `/var/lib/pertisk-bproxy` | `/var/lib/pertisk-proxy` |
| Logs | `journalctl -u pertisk-bproxy` | `journalctl -u pertisk-proxy` |
| Admin | `:9080` and `https://admin.blood.pertisk.com` | same ports after swap |

Listen ports after switch: `:80`, `:443` TCP+UDP, management `:9080`, metrics `:9990`.

## Backup

Take this before the first Blood process opens a production DB:

```sh
STAMP=$(date -u +%Y%m%dT%H%M%SZ)
sudo mkdir -p /var/backups/pertisk-cutover-$STAMP
sudo cp -a /var/lib/pertisk-proxy/proxy.sqlite /var/backups/pertisk-cutover-$STAMP/ 2>/dev/null || true
sudo cp -a /var/lib/pertisk-bproxy /var/backups/pertisk-cutover-$STAMP/data
sudo cp -a /etc/pertisk-bproxy /var/backups/pertisk-cutover-$STAMP/etc
sudo systemctl cat pertisk-bproxy > /tmp/pertisk-bproxy.service
sudo cp /tmp/pertisk-bproxy.service /var/backups/pertisk-cutover-$STAMP/
sudo tar -C /var/backups -czf /var/backups/pertisk-cutover-$STAMP.tgz pertisk-cutover-$STAMP
```

Lab backup from 2026-12-29: `/var/backups/pertisk-bproxy-t20-20261229T135143Z.tgz`.

## Lab inventory (`10.1.1.78`)

- Package `pertisk-bproxy-0.2.47`. `pertisk-proxy` is not installed.
- Sites: `admin.blood.pertisk.com` → `127.0.0.1:9080`, `www.pertisk.com` and `pertisk.com` → `10.1.1.148:8801`, `prometheus.pertisk.com` → `10.1.1.148:9090`.
- TLS: ACME DNS-01 via Cloudflare for `pertisk.com`, `*.pertisk.com`, `*.blood.pertisk.com`. Production Let's Encrypt (`PERTISK_ACME_STAGING=0`).
- DNS provider row: Cloudflare. Tunnel server on `:7700` is down. No Kubernetes on this host. Logging storage is memory. Scylla is unavailable. SMTP and S3 are present and currently disabled.
- HTTP/1.1, HTTP/2, and HTTP/3 answered 200 for `pertisk.com`. TLS 1.2 handshake fails (`protocol version`). Blood serves TLS 1.3 only.

## Dual-run

Keep the live unit on `:80` / `:443`. Copy the DB and start a second process:

```sh
sudo mkdir -p /var/lib/pertisk-bproxy/dual
sudo cp -a /var/lib/pertisk-bproxy/proxy.sqlite /var/lib/pertisk-bproxy/certs /var/lib/pertisk-bproxy/acme /var/lib/pertisk-bproxy/dual/
sudo chown -R pertisk-bproxy:pertisk-bproxy /var/lib/pertisk-bproxy/dual
sudo -u pertisk-bproxy bash -lc '
  cd /var/lib/pertisk-bproxy/dual
  export PERTISK_DB_PATH=/var/lib/pertisk-bproxy/dual/proxy.sqlite
  export PERTISK_ADMIN_DIST=/usr/share/pertisk-bproxy/admin/dist
  export ROUTES_CONFIG=/var/lib/pertisk-bproxy/dual/routes.yaml
  export ROUTES_WATCH=false
  export LISTEN_HTTP=[::]:18080 LISTEN_HTTPS=[::]:18443 LISTEN_H3_UDP=[::]:18443
  export PERTISK_MANAGEMENT_ADDR=[::]:19080 PERTISK_METRICS_ADDR=127.0.0.1:19990
  /usr/bin/pertisk-bproxy
'
```

Smoke `http://127.0.0.1:18080/healthz`, admin login on `:19080`, and `curl --resolve pertisk.com:18443:127.0.0.1 https://pertisk.com:18443/`. Stop the dual process before leaving the host.

Lab dual-run on 2026-12-29 loaded 4 routes from the DB copy. Live `:80` / `:443` stayed up. Dual HTTP, HTTPS, health, and admin login succeeded.

## Switch

On a host that still runs Rust:

```sh
sudo systemctl stop pertisk-proxy
sudo systemctl disable pertisk-proxy
sudo dnf install ./pertisk-bproxy-*.rpm
sudo systemctl enable --now pertisk-bproxy
```

Keep the Rust package installed. Watch:

```sh
journalctl -u pertisk-bproxy -f
curl -fsS http://127.0.0.1/healthz
curl -fsS --resolve pertisk.com:443:127.0.0.1 https://pertisk.com/
```

Watch 502s, TLS handshake failures, and Auto-SSL lines.

## Rollback

```sh
sudo systemctl stop pertisk-bproxy
sudo systemctl disable pertisk-bproxy
sudo systemctl enable --now pertisk-proxy
# if Blood wrote the DB:
# sudo cp -a /var/backups/pertisk-cutover-$STAMP/proxy.sqlite /var/lib/pertisk-proxy/proxy.sqlite
```

Lab host has no Rust unit, so rollback there is restore the Blood tarball and restart `pertisk-bproxy`.

## Remaining gaps

- Blood TLS is unaudited. Lab/staging only until a written risk acceptance.
- TLS 1.2 clients fail. Provide a TLS 1.2 terminator or accept TLS 1.3-only.
- T03: origin `Host` is the inbound public hostname (port stripped). HTTP, HTTPS, H2, and H3 inject `X-Real-IP` from the socket peer.
- T04: owned fronts stream inbound request bodies to HTTP/1.1 origins. HTTP/2 origin hops still buffer.
- Management `/api/ws` upgrades on the cleartext admin listener. Logs snapshots are still unfiltered, matching SSE.
- `scripts/get.sh` waits until this task closes.

## Lab bench (2026-12-29, Blood 0.2.47 only)

Rust was not installed on the lab host, so these are Blood numbers:

- HTTP/1.1 `/healthz`: 2616 req/s, p99 45 ms (`wrk` 16 conn, 8 s)
- HTTP/1.1 `Host: pertisk.com`: 1574 req/s, p99 21 ms
- HTTP/2 `https://pertisk.com/`: 200/200 ok, p99 31 ms (`h2load` 4 conn, 200 req)
- HTTP/3: 20/20 `curl --http3-only` 200

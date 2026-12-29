# Reverse tunnel

`pertisk-tunnel-server` and `pertisk-tunnel-client` stay on the current Rust release train. Blood does not rewrite the QUIC tunnel protocol. The Blood proxy only needs loopback upstreams and an optional status fetch for Admin → Tunnels.

```text
Internet ──▶ pertisk-bproxy :80/:443
                 │
                 ▼
           127.0.0.1:18080   ◀── pertisk-tunnel-server (loopback only)
                 ▲
                 │ QUIC UDP :7000 (token auth)
                 │
           pertisk-tunnel-client (homelab / laptop)
                 │
                 ▼
           127.0.0.1:3000  or  a LAN TCP/HTTPS backend
```

Build and package the Rust binaries from `/Users/dotnetnat/projects/pertisk-tech/pertisk-proxy`:

```bash
make tunnel
```

Install `pertisk-tunnel-server` on the VPS and `pertisk-tunnel-client` on the laptop with matching tokens and tunnel names. Setup details stay in that repo's [docs/tunnel.md](https://github.com/pertisktech/pertisk-proxy).

## Sites

Point a Site upstream at the tunnel loopback port:

| Backend | Site upstream |
|---------|----------------|
| HTTP app on the laptop | `http://127.0.0.1:<remote_port>` |
| HTTPS backend (Proxmox, etc.) | `https://127.0.0.1:<remote_port>` |

The tunnel is raw TCP. Public TLS stays on pertisk-bproxy.

## Admin status

The tunnel server serves `http://127.0.0.1:7700/status` by default. The management API proxies that JSON for the authenticated Tunnels page:

```bash
# /etc/pertisk-bproxy/pertisk-bproxy.conf
PERTISK_TUNNEL_STATUS_URL=http://127.0.0.1:7700/status
```

`GET /api/tunnel/status` uses a 3s timeout. A down tunnel server returns `502` `{ "error": "..." }`. The live `tunnel` channel falls back to `{"online":false,"tunnels":[]}` so EventSource stays JSON.

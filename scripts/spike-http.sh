#!/bin/sh
set -eu
root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
cd "$root"
blood build bproxy.main
python3 scripts/origin.py >/tmp/bproxy-origin.log 2>&1 &
origin_pid=$!
LISTEN_HTTP=127.0.0.1:18080 ROUTES_CONFIG=examples/routes.yaml ./bproxy >/tmp/bproxy-proxy.log 2>&1 &
proxy_pid=$!
cleanup() {
  kill "$proxy_pid" "$origin_pid" 2>/dev/null || true
}
trap cleanup EXIT
sleep 0.4
curl -sf http://127.0.0.1:18080/healthz >/dev/null
curl -sf -H 'Host: app.example.com' 'http://127.0.0.1:18080/api/x?z=1'
echo
curl -s -o /dev/null -w 'unknown-host %{http_code}\n' -H 'Host: unknown.example' http://127.0.0.1:18080/
kill "$origin_pid"
sleep 0.2
curl -s -o /dev/null -w 'refused %{http_code}\n' -H 'Host: app.example.com' http://127.0.0.1:18080/api/x
curl -sf http://127.0.0.1:18080/healthz >/dev/null
echo spike-ok

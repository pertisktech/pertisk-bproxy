#!/bin/sh
# Dump proxy_config.current from a Blood or Rust admin SQLite file.
set -eu
db="${1:-}"
if [ -z "$db" ]; then
    echo "usage: $0 path/to/proxy.sqlite" >&2
    exit 2
fi
sqlite3 "$db" "SELECT value FROM proxy_config WHERE key = 'current';"

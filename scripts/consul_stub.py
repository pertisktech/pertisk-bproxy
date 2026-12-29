#!/usr/bin/env python3
"""Minimal Consul health API stub for T06 discovery tests."""

from __future__ import annotations

import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def do_GET(self):
        endpoints = json.loads(os.environ.get("CONSUL_ENDPOINTS", "[]"))
        body = json.dumps(endpoints).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Connection", "close")
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, fmt, *args):
        return


if __name__ == "__main__":
    port = int(os.environ.get("CONSUL_PORT", "18500"))
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()

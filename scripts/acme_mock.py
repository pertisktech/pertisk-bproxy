#!/usr/bin/env python3
"""Lab ACME directory that signs the proxy CSR after HTTP-01.

Not a production CA. Blood TLS and ACME crypto are unaudited.
"""

from __future__ import annotations

import base64
import json
import os
import secrets
import subprocess
import tempfile
import threading
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse


def b64url_decode(text: str) -> bytes:
    pad = "=" * ((4 - len(text) % 4) % 4)
    return base64.urlsafe_b64decode(text + pad)


def pem_wrap(kind: str, der: bytes) -> str:
    body = base64.encodebytes(der).decode("ascii")
    return f"-----BEGIN {kind}-----\n{body}-----END {kind}-----\n"


class AcmeState:
    def __init__(self, base: str, http01: str, work: Path) -> None:
        self.base = base.rstrip("/")
        self.http01 = http01.rstrip("/")
        self.work = work
        self.lock = threading.Lock()
        self.nonces: set[str] = set()
        self.orders: dict[str, dict] = {}
        self.authz: dict[str, dict] = {}
        self.challenges: dict[str, dict] = {}
        self.certs: dict[str, str] = {}
        self.ca_key = work / "ca.key"
        self.ca_crt = work / "ca.crt"
        self._ensure_ca()

    def _ensure_ca(self) -> None:
        if self.ca_crt.exists() and self.ca_key.exists():
            return
        cfg = self.work / "ca.cnf"
        cfg.write_text(
            "[req]\n"
            "distinguished_name = dn\n"
            "x509_extensions = v3\n"
            "prompt = no\n"
            "[dn]\n"
            "CN = pertisk-acme-mock\n"
            "[v3]\n"
            "basicConstraints = critical,CA:TRUE\n"
            "keyUsage = critical,keyCertSign,cRLSign\n",
            encoding="utf-8",
        )
        subprocess.check_call(
            [
                "openssl",
                "req",
                "-x509",
                "-newkey",
                "rsa:2048",
                "-keyout",
                str(self.ca_key),
                "-out",
                str(self.ca_crt),
                "-days",
                "2",
                "-nodes",
                "-config",
                str(cfg),
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )

    def nonce(self) -> str:
        value = secrets.token_urlsafe(16)
        with self.lock:
            self.nonces.add(value)
        return value

    def take_nonce(self, value: str) -> bool:
        with self.lock:
            if value not in self.nonces:
                return False
            self.nonces.remove(value)
            return True

    def decode_jws(self, raw: bytes) -> tuple[dict, dict]:
        doc = json.loads(raw.decode("utf-8"))
        protected = json.loads(b64url_decode(doc["protected"]))
        payload = {}
        if doc.get("payload"):
            payload = json.loads(b64url_decode(doc["payload"]))
        nonce = protected.get("nonce", "")
        if not self.take_nonce(nonce):
            raise ValueError("bad nonce")
        return protected, payload

    def new_order(self, payload: dict) -> dict:
        ids = payload.get("identifiers") or []
        if not ids:
            raise ValueError("identifiers required")
        oid = secrets.token_hex(8)
        aid = secrets.token_hex(8)
        cid = secrets.token_hex(8)
        token = secrets.token_urlsafe(16)
        host = ids[0]["value"]
        order = {
            "id": oid,
            "status": "pending",
            "identifiers": ids,
            "authorizations": [f"{self.base}/authz/{aid}"],
            "finalize": f"{self.base}/finalize/{oid}",
        }
        auth = {
            "id": aid,
            "status": "pending",
            "identifier": {"type": "dns", "value": host},
            "challenges": [
                {
                    "type": "http-01",
                    "url": f"{self.base}/chall/{cid}",
                    "token": token,
                    "status": "pending",
                }
            ],
        }
        with self.lock:
            self.orders[oid] = order
            self.authz[aid] = auth
            self.challenges[cid] = {"order": oid, "authz": aid, "token": token, "host": host}
        return order

    def validate_http01(self, cid: str) -> None:
        with self.lock:
            chall = dict(self.challenges[cid])
        url = f"{self.http01}/.well-known/acme-challenge/{chall['token']}"
        req = urllib.request.Request(url, headers={"Host": chall["host"]})
        try:
            with urllib.request.urlopen(req, timeout=5) as resp:
                body = resp.read().decode("utf-8").strip()
        except urllib.error.URLError as err:
            raise ValueError(f"http-01 fetch failed: {err}") from err
        if not body.startswith(chall["token"] + "."):
            raise ValueError("http-01 key authorization mismatch")
        with self.lock:
            self.authz[chall["authz"]]["status"] = "valid"
            self.authz[chall["authz"]]["challenges"][0]["status"] = "valid"
            self.orders[chall["order"]]["status"] = "ready"

    def finalize(self, oid: str, payload: dict) -> dict:
        csr_der = b64url_decode(payload.get("csr", ""))
        if not csr_der:
            raise ValueError("csr required")
        csr_pem = pem_wrap("CERTIFICATE REQUEST", csr_der)
        csr_path = self.work / f"{oid}.csr"
        cert_path = self.work / f"{oid}.crt"
        csr_path.write_text(csr_pem, encoding="utf-8")
        host = "localhost"
        with self.lock:
            ids = self.orders.get(oid, {}).get("identifiers") or []
            if ids:
                host = ids[0].get("value") or host
        ext_path = self.work / f"{oid}.ext"
        ext_path.write_text(
            "basicConstraints=CA:FALSE\n"
            "keyUsage=digitalSignature\n"
            "extendedKeyUsage=serverAuth\n"
            f"subjectAltName=DNS:{host}\n",
            encoding="utf-8",
        )
        subprocess.check_call(
            [
                "openssl",
                "x509",
                "-req",
                "-in",
                str(csr_path),
                "-CA",
                str(self.ca_crt),
                "-CAkey",
                str(self.ca_key),
                "-CAcreateserial",
                "-out",
                str(cert_path),
                "-days",
                "2",
                "-extfile",
                str(ext_path),
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )
        leaf = cert_path.read_text(encoding="utf-8")
        chain = leaf + self.ca_crt.read_text(encoding="utf-8")
        with self.lock:
            self.certs[oid] = chain
            self.orders[oid]["status"] = "valid"
            self.orders[oid]["certificate"] = f"{self.base}/cert/{oid}"
            return dict(self.orders[oid])


STATE: AcmeState | None = None


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt: str, *args) -> None:
        return

    def _nonce_headers(self) -> None:
        assert STATE is not None
        self.send_header("Replay-Nonce", STATE.nonce())
        self.send_header("Cache-Control", "no-store")

    def _send(self, status: int, body: bytes, content_type: str, location: str | None = None) -> None:
        self.send_response(status)
        self._nonce_headers()
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(body)))
        if location:
            self.send_header("Location", location)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def do_HEAD(self) -> None:
        self.do_GET()

    def do_GET(self) -> None:
        assert STATE is not None
        path = urlparse(self.path).path
        if path == "/directory":
            body = json.dumps(
                {
                    "newNonce": f"{STATE.base}/nonce",
                    "newAccount": f"{STATE.base}/account",
                    "newOrder": f"{STATE.base}/order",
                }
            ).encode("utf-8")
            self._send(200, body, "application/json")
            return
        if path == "/nonce":
            self._send(200, b"", "application/octet-stream")
            return
        if path.startswith("/cert/"):
            oid = path.rsplit("/", 1)[-1]
            pem = STATE.certs.get(oid)
            if not pem:
                self._send(404, b"missing", "text/plain")
                return
            self._send(200, pem.encode("utf-8"), "application/pem-certificate-chain")
            return
        self._send(404, b"not found", "text/plain")

    def do_POST(self) -> None:
        assert STATE is not None
        path = urlparse(self.path).path
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length)
        try:
            _, payload = STATE.decode_jws(raw)
        except Exception as err:
            self._send(400, json.dumps({"detail": str(err)}).encode("utf-8"), "application/problem+json")
            return
        try:
            if path == "/account":
                self._send(201, b"{}", "application/json", f"{STATE.base}/acct/1")
                return
            if path == "/order":
                order = STATE.new_order(payload)
                body = json.dumps(order).encode("utf-8")
                self._send(201, body, "application/json", f"{STATE.base}/order/{order['id']}")
                return
            if path.startswith("/authz/"):
                aid = path.rsplit("/", 1)[-1]
                auth = STATE.authz.get(aid)
                if not auth:
                    self._send(404, b"{}", "application/json")
                    return
                self._send(200, json.dumps(auth).encode("utf-8"), "application/json")
                return
            if path.startswith("/chall/"):
                cid = path.rsplit("/", 1)[-1]
                STATE.validate_http01(cid)
                chall = STATE.challenges[cid]
                auth = STATE.authz[chall["authz"]]
                self._send(200, json.dumps(auth["challenges"][0]).encode("utf-8"), "application/json")
                return
            if path.startswith("/order/"):
                oid = path.rsplit("/", 1)[-1]
                order = STATE.orders.get(oid)
                if not order:
                    self._send(404, b"{}", "application/json")
                    return
                self._send(200, json.dumps(order).encode("utf-8"), "application/json")
                return
            if path.startswith("/finalize/"):
                oid = path.rsplit("/", 1)[-1]
                order = STATE.finalize(oid, payload)
                self._send(200, json.dumps(order).encode("utf-8"), "application/json")
                return
            if path.startswith("/cert/"):
                oid = path.rsplit("/", 1)[-1]
                pem = STATE.certs.get(oid, "")
                self._send(200, pem.encode("utf-8"), "application/pem-certificate-chain")
                return
        except Exception as err:
            self._send(403, json.dumps({"detail": str(err)}).encode("utf-8"), "application/problem+json")
            return
        self._send(404, b"not found", "text/plain")


def main() -> None:
    global STATE
    host = os.environ.get("ACME_MOCK_HOST", "127.0.0.1")
    port = int(os.environ.get("ACME_MOCK_PORT", "14000"))
    http01 = os.environ.get("ACME_HTTP01_BASE", "http://127.0.0.1:18180")
    work = Path(os.environ.get("ACME_MOCK_DIR", tempfile.mkdtemp(prefix="acme-mock-")))
    work.mkdir(parents=True, exist_ok=True)
    STATE = AcmeState(f"http://{host}:{port}", http01, work)
    httpd = ThreadingHTTPServer((host, port), Handler)
    print(f"acme mock http://{host}:{port}/directory", flush=True)
    httpd.serve_forever()


if __name__ == "__main__":
    main()

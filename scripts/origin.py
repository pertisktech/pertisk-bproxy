#!/usr/bin/env python3
"""Tiny origin used by the HTTP reverse-proxy spike."""

from __future__ import annotations

import base64
import hashlib
import os
import socket
import struct
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

WS_GUID = "258EAFA5-E914-47DA-95CA-C5AB0DC85B11"


def _ws_accept(key: str) -> str:
    digest = hashlib.sha1((key + WS_GUID).encode("ascii")).digest()
    return base64.b64encode(digest).decode("ascii")


def _recv_exact(conn: socket.socket, n: int) -> bytes:
    buf = bytearray()
    while len(buf) < n:
        chunk = conn.recv(n - len(buf))
        if not chunk:
            raise ConnectionError("eof")
        buf.extend(chunk)
    return bytes(buf)


def _read_ws_frame(conn: socket.socket) -> tuple[int, bytes]:
    hdr = _recv_exact(conn, 2)
    opcode = hdr[0] & 0x0F
    masked = (hdr[1] & 0x80) != 0
    length = hdr[1] & 0x7F
    if length == 126:
        length = struct.unpack("!H", _recv_exact(conn, 2))[0]
    elif length == 127:
        length = struct.unpack("!Q", _recv_exact(conn, 8))[0]
    mask = _recv_exact(conn, 4) if masked else b""
    payload = bytearray(_recv_exact(conn, length))
    if masked:
        for i in range(len(payload)):
            payload[i] ^= mask[i % 4]
    return opcode, bytes(payload)


def _write_ws_frame(conn: socket.socket, opcode: int, payload: bytes) -> None:
    header = bytearray([0x80 | (opcode & 0x0F)])
    n = len(payload)
    if n < 126:
        header.append(n)
    elif n < 65536:
        header.append(126)
        header.extend(struct.pack("!H", n))
    else:
        header.append(127)
        header.extend(struct.pack("!Q", n))
    conn.sendall(header + payload)


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def _send(self, body: bytes):
        self.send_response(200)
        self.send_header("Content-Type", "text/plain")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("X-Origin", "1")
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(body)

    def do_GET(self):
        if self.headers.get("Upgrade", "").lower() == "websocket":
            self._websocket()
            return
        if self.path.startswith("/sse"):
            self.send_response(200)
            self.send_header("Content-Type", "text/event-stream")
            self.send_header("Cache-Control", "no-cache")
            self.send_header("X-Origin", "1")
            self.send_header("Connection", "close")
            self.end_headers()
            for i in range(3):
                self.wfile.write(f"data: tick-{i}\n\n".encode())
                self.wfile.flush()
                time.sleep(0.2)
            return
        if self.path.startswith("/chunked"):
            self.send_response(200)
            self.send_header("Content-Type", "text/plain")
            self.send_header("Transfer-Encoding", "chunked")
            self.send_header("X-Origin", "1")
            self.end_headers()
            self.wfile.write(b"9\r\nchunk-one\r\n9\r\nchunk-two\r\n0\r\n\r\n")
            return
        oid = os.environ.get("ORIGIN_ID", "")
        body = (
            f"path={self.path} host={self.headers.get('Host')} "
            f"conn={self.headers.get('Connection')} "
            f"ka={self.headers.get('Keep-Alive')} "
            f"te={self.headers.get('TE')} "
            f"upgrade={self.headers.get('Upgrade')} "
            f"xfh={self.headers.get('X-Forwarded-Host')} "
            f"xfproto={self.headers.get('X-Forwarded-Proto')} "
            f"xff={self.headers.get('X-Forwarded-For')} "
            f"xri={self.headers.get('X-Real-IP')} "
            f"origin={oid}"
        ).encode()
        self._send(body)

    def _websocket(self):
        key = self.headers.get("Sec-WebSocket-Key", "")
        self.send_response(101, "Switching Protocols")
        self.send_header("Upgrade", "websocket")
        self.send_header("Connection", "Upgrade")
        self.send_header("Sec-WebSocket-Accept", _ws_accept(key))
        self.end_headers()
        conn = self.connection
        try:
            while True:
                opcode, payload = _read_ws_frame(conn)
                if opcode == 0x8:
                    _write_ws_frame(conn, 0x8, payload)
                    break
                if opcode in (0x1, 0x2, 0x9):
                    reply = 0xA if opcode == 0x9 else opcode
                    _write_ws_frame(conn, reply, payload)
        except (ConnectionError, OSError):
            return

    def _mark_stream(self):
        path = os.environ.get("ORIGIN_STREAM_MARK")
        if not path:
            return
        with open(path, "w", encoding="utf-8") as mark:
            mark.write("got")
            mark.flush()

    def _read_chunked(self) -> bytes:
        data = bytearray()
        marked = False
        while True:
            line = self.rfile.readline()
            if not line:
                break
            size = int(line.split(b";", 1)[0].strip() or b"0", 16)
            if size == 0:
                while True:
                    trailer = self.rfile.readline()
                    if trailer in (b"\r\n", b"\n", b""):
                        break
                break
            chunk = self.rfile.read(size)
            self.rfile.read(2)
            if not marked:
                self._mark_stream()
                marked = True
            data.extend(chunk)
        return bytes(data)

    def _read_request_body(self) -> bytes:
        te = (self.headers.get("Transfer-Encoding") or "").lower()
        if "chunked" in te:
            return self._read_chunked()
        n = int(self.headers.get("Content-Length", "0") or "0")
        if n <= 0:
            return b""
        first = self.rfile.read(1)
        self._mark_stream()
        rest = self.rfile.read(n - 1) if n > 1 else b""
        return first + rest

    def do_POST(self):
        data = self._read_request_body()
        self._send(f"posted={len(data)}".encode())

    def do_HEAD(self):
        self.do_GET()

    def log_message(self, fmt, *args):
        return


if __name__ == "__main__":
    port = int(os.environ.get("ORIGIN_PORT", "18081"))
    ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()

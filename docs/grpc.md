# gRPC and gRPC-Web

Blood toolchain 0.0.26. Lab only: Blood TLS and crypto are unaudited.

## Classification

Requests are gRPC when `Content-Type` starts with `application/grpc`, or gRPC-Web when the type starts with `application/grpc-web`, `x-grpc-web: 1`, or `grpc-metadata-*` on a POST RPC path. Connect JSON (`application/connect` or `Connect-Protocol-Version`) is not gRPC.

Native gRPC requires HTTP/2 and POST. HTTP/1.1 native gRPC returns HTTP 200 with `grpc-status: 3` and `grpc-message: gRPC requires HTTP/2`. HTTP/3 returns the same class of error because that front is not HTTP/2.

gRPC-Web is allowed on HTTP/1.1 and HTTP/2.

## Upstream

Native gRPC uses an HTTP/2 origin (`h2c` when the origin is cleartext). Port 8090 and `api.omni.pertisk.com` are treated as h2c-only. gRPC-Web stays HTTP/1.1 unless the origin is h2c-only.

Native paths strip a leading `/api` before the origin hop. Cookie headers are merged. gRPC calls use the long-lived timeout `PERTISK_GRPC_TIMEOUT_MS`.

Omni UI hosts force native `application/grpc` on `/api/` RPC paths to gRPC-Web. Disable with `PERTISK_OMNI_GRPC=0`.

## Metrics

`pertisk_grpc_requests_total` counts classified gRPC and gRPC-Web requests.

## Lab

```sh
curl -k --http2 --resolve app.example.com:18444:127.0.0.1 \
  -H 'content-type: application/grpc' -H 'te: trailers' \
  --data-binary $'\x00\x00\x00\x00\x00' \
  https://app.example.com:18444/pkg.Svc/Meth
curl -k --http1.1 --resolve app.example.com:18444:127.0.0.1 \
  -H 'content-type: application/grpc-web+proto' \
  --data-binary $'\x00\x00\x00\x00\x00' \
  https://app.example.com:18444/api/pkg.Svc/Meth
```

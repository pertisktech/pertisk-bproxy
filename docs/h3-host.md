# HTTP/3 host packages

Blood `pkg/http.h3` / `pkg/quic` need ngtcp2 and OpenSSL 3.5+ with QUIC TLS callbacks.

- macOS: `brew install libngtcp2 openssl`
- Linux: ngtcp2 1.23+ with the OpenSSL crypto backend (Blood 0.0.26 uses the `*2` APIs; AlmaLinux EPEL 1.22 is too old) and OpenSSL 3.5+. Install to `/usr/local` so the Blood Linux link line finds the headers and libs.

The Blood H3 server is a single-threaded UDP reactor. `pkg/quic` `ServerConfig` currently holds one PEM identity, so the H3 listener presents the default/first identity and reloads it when `tls_generation` changes. TCP HTTPS keeps the full SNI store.

Interop: `curl --http3-only`.

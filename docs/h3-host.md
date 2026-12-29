# HTTP/3 host packages

Needed later for T14. Not required for the HTTP/1.1 data plane.

- `libngtcp2` (and matching `libngtcp2_crypto`)
- OpenSSL 3.5+ on macOS and Linux

Blood `pkg/http.h3` / `pkg/quic` are early, single-threaded UDP, and currently sit on ngtcp2 + OpenSSL. Install those libraries on the build host before enabling the H3 listener.

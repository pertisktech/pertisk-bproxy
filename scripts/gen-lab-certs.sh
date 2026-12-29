#!/bin/sh
# Lab-only RSA leaves for Blood TLS tests. Not for production.
set -eu
dest="${1:-pkg/tlsfront/testdata}"
mkdir -p "$dest"
mk() {
  name="$1"
  cn="$2"
  san="$3"
  cfg="$(mktemp)"
  cat > "$cfg" <<EOF
[req]
distinguished_name = dn
x509_extensions = v3
prompt = no
[dn]
CN = $cn
[v3]
basicConstraints = critical,CA:FALSE
keyUsage = critical,digitalSignature
extendedKeyUsage = serverAuth
subjectAltName = $san
EOF
  openssl req -x509 -newkey rsa:2048 -keyout "$dest/$name.key" -out "$dest/$name.crt" \
    -days 3650 -nodes -config "$cfg" >/dev/null 2>&1
  rm -f "$cfg"
}
mk app.example.com app.example.com "DNS:app.example.com"
mk other.example.com other.example.com "DNS:other.example.com"
mk wild.example.com example.com "DNS:*.example.com,DNS:example.com"
mk mismatch.example.com mismatch.example.com "DNS:mismatch.example.com"
mk uncovered.example.com uncovered.example.com "DNS:uncovered.example.com"
openssl rsa -in "$dest/app.example.com.key" -aes256 -passout pass:labtest \
  -out "$dest/app.encrypted.key" >/dev/null 2>&1
echo "wrote lab certs in $dest"

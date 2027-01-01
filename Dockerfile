# Blood Kubernetes ingress image: binary, admin dist, CA certs, dummy TLS identity.
# PREBUILT=1 copies docker/.bin/pertisk-ingress instead of compiling in-image.
# Blood ingress does not serve HTTP/3, so this image has no ngtcp2.

ARG UBUNTU_IMAGE=ubuntu:26.04
ARG BLOOD_VERSION=0.0.29
ARG BLOOD_OPT=3
ARG BLOOD_CPU=
ARG PREBUILT=0

FROM ${UBUNTU_IMAGE} AS builder
ARG BLOOD_VERSION
ARG BLOOD_OPT
ARG BLOOD_CPU
ARG PREBUILT
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates clang curl gcc git libc6-dev lld python3 \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /src
COPY docker/.bin /prebuilt
COPY docker/install-blood.sh /usr/local/sbin/install-blood.sh
COPY workspace.blood package.lock ./
COPY apps ./apps
COPY pkg ./pkg
RUN set -eux; \
    mkdir -p /out; \
    if [ "$PREBUILT" = "1" ] && [ -x /prebuilt/pertisk-ingress ]; then \
      install -m 0755 /prebuilt/pertisk-ingress /out/pertisk-ingress; \
    else \
      chmod +x /usr/local/sbin/install-blood.sh; \
      BLOOD_VERSION="$BLOOD_VERSION" /usr/local/sbin/install-blood.sh; \
      export PATH="/usr/local/bin:/opt/blood/bin:$PATH"; \
      if [ -n "${BLOOD_CPU}" ]; then export BLOOD_CPU; fi; \
      blood build bingress.main --release --opt "${BLOOD_OPT}" -o /out/pertisk-ingress; \
    fi

FROM ${UBUNTU_IMAGE}
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates apache2-utils openssl \
    && rm -rf /var/lib/apt/lists/* \
    && mkdir -p /var/lib/pertisk-bproxy /usr/share/pertisk-bproxy/admin /etc/pertisk-ingress \
    && chown -R 65532:65532 /var/lib/pertisk-bproxy
COPY --from=builder /out/pertisk-ingress /usr/local/bin/pertisk-ingress
COPY admin/dist /usr/share/pertisk-bproxy/admin/dist
COPY apps/ingress/testdata/dummy.crt /etc/pertisk-ingress/dummy.crt
COPY apps/ingress/testdata/dummy.key /etc/pertisk-ingress/dummy.key
ENV PERTISK_ADMIN_DIST=/usr/share/pertisk-bproxy/admin/dist
ENV PERTISK_DB_PATH=/var/lib/pertisk-bproxy/proxy.sqlite
ENV PERTISK_MANAGEMENT_ADDR=0.0.0.0:9080
ENV LISTEN_HTTP=0.0.0.0:8080
ENV LISTEN_HTTPS=0.0.0.0:8443
ENV PERTISK_INGRESS_DUMMY_CERT=/etc/pertisk-ingress/dummy.crt
ENV PERTISK_INGRESS_DUMMY_KEY=/etc/pertisk-ingress/dummy.key
ENV SSL_CERT_FILE=/etc/ssl/certs/ca-certificates.crt
VOLUME /var/lib/pertisk-bproxy
EXPOSE 8080 8443 9080
ENTRYPOINT ["/usr/local/bin/pertisk-ingress"]

# pertisk-bproxy-ingress Helm Chart

Deploy the Blood **pertisk-ingress** binary as a Kubernetes Ingress + Gateway API controller.

Blood TLS and cryptography in toolchain 0.0.26 are pre-alpha and unaudited. Lab and staging only.

## Prerequisites

- Kubernetes 1.28+
- For Gateway API mode: install [Gateway API CRDs](https://gateway-api.sigs.k8s.io/guides/) before enabling `gatewayApi.enabled=true`

## Install

```bash
helm upgrade --install pertisk-bproxy-ingress deploy/helm/pertisk-ingress \
  -n pertisk-bproxy --create-namespace
```

Published chart: `pertisk/pertisk-bproxy-ingress` on `https://charts.tools.thaidevops.co`.

Kind / local image:

```bash
kind load docker-image pertisk-ingress:t18 --name pertisk-t16
KUBECONFIG=/tmp/pertisk-t16.kubeconfig helm upgrade --install pertisk-bproxy-ingress \
  deploy/helm/pertisk-ingress -n pertisk-bproxy --create-namespace \
  -f deploy/helm/pertisk-ingress/values-kind.yaml
```

Use an isolated kubeconfig. Do not apply this chart to a production context.

## Modes

| Mode | Values | User creates |
|------|--------|--------------|
| Ingress only | `gatewayApi.enabled: false` | `Ingress` with `ingressClassName: pertisk-proxy` |
| Gateway API only | `ingressClassResource.enabled: false`, `gatewayApi.enabled: true` | `Gateway` + `HTTPRoute` |
| Both | `gatewayApi.enabled: true` | Either or both |

## Admin UI

Management API is on port **9080**. Port-forward:

```bash
kubectl port-forward svc/pertisk-bproxy-ingress 9080:9080 -n pertisk-bproxy
```

Fresh SQLite login is `admin` / `admin`. Change it after first boot.

## Key environment variables (set by chart)

- `PERTISK_INGRESS_CLASS` / `PERTISK_GATEWAY_CLASS`
- `PERTISK_GATEWAY_API_ENABLED`
- `PERTISK_MANAGEMENT_ADDR` — admin UI bind address
- `PERTISK_ADMIN_DIST` — React admin files
- `PERTISK_DB_PATH` — SQLite path
- `PERTISK_HELM_NAMESPACE` — release namespace (`pertisk-bproxy`)
- GeoIP: `PERTISK_GEOIP_COUNTRY_DB` / `PERTISK_GEOIP_ASN_DB` when `geoip.enabled`

Blood ingress terminates TLS on 8443 with the dummy identity in the image, then SNI certificates from Secrets. HTTP/3 is not served by this binary yet; `service.http3Port` can stay unset on lab clusters.

# T16 — Kubernetes Ingress controller

**Phase:** 6  
**Depends on:** T05, T09, T12  
**Rust sources:** `src/ingress/*`, `src/bin/ingress.rs`, `src/controller.rs`, `src/api/kubernetes.rs`, `deploy/helm/pertisk-ingress/`

## Goal

Second binary watches Ingress and Gateway API objects and programs the same data plane.

## Work

- [ ] Kubernetes client over HTTPS + service-account token (no Blood kube package). List/watch Ingress, Service, Secret, Endpoints/EndpointSlice, Gateway, HTTPRoute.
- [ ] Filter by `INGRESS_CLASS` / `PERTISK_INGRESS_CLASS` (default `pertisk`).
- [ ] Translate rules into the router snapshot (hosts, paths, backends).
- [ ] TLS secrets → cert store. Bind HTTPS with SNI even before the first secret exists (cert-manager race).
- [ ] Annotations `proxy.pertisk.tech/*` for GeoIP, WAF, bot, captcha.
- [ ] Leader election.
- [ ] Gateway API if `PERTISK_GATEWAY_API_ENABLED` (default true).
- [ ] Admin Kubernetes pages and `/api/kubernetes/*`.
- [ ] CRDs `PertiskIngress` / `PertiskBackend` if still used by the chart.
- [ ] Status updates on Ingress objects.

## Acceptance

- In a kind/k3s cluster, creating an Ingress makes `curl` through the controller reach the backend Service.
- Deleting the Ingress removes the route.

## Out of scope for first ingress cut

Rewriting the Helm chart from scratch. Swap the image and binary name; keep CRDs.

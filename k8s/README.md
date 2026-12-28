# Kubernetes Ingress and Gateway API Lab — Execution Guide

 Deploy the common application stack once, then choose either the Ingress track or the Gateway API track. They are alternatives for the external routing layer; do not bind the same hostname to both controllers at the same time unless you intentionally use separate external IPs/DNS records.

## Folder layout

```text
k8s/
├── common/                  # Shared namespaces, storage, MetalLB, DBs and apps
├── ingress/
│   ├── 00-install/          # F5 NGINX controller installation and values
│   ├── 01-tls/              # Local lab TLS Secret creation
│   ├── 02-host-based/       # Separate domains -> separate Services
│   ├── 03-path-based/       # One domain -> multiple Services (F5 master/minion)
│   └── 04-validation/
└── gateway-api/
    ├── 00-install/
    ├── 01-base-gateway/
    ├── 02-host-and-path-routing/
    ├── 03-url-rewrite/
    ├── 04-weighted-traffic-split/
    ├── 05-header-based-routing/
    ├── 06-http-to-https-redirect/
    └── 07-validation/
```

## 0. Prerequisites

- Kubernetes cluster and `kubectl` configured.
- Helm 3 installed.
- MetalLB installed and configured if this is a bare-metal/VMware cluster.
- A `local-path` provisioner installed if using the supplied `local-path` StorageClass.
- The IPs in `common/02-metallb-address-pool.yaml` must be unused and excluded from DHCP.
- The application images referenced in `common/04-applications.yaml` must be pullable by cluster nodes.

The supplied database manifests contain demo credentials. They are for a disposable lab only; do not use these passwords in production.

## 1. Deploy common infrastructure — execute once

From the extracted archive root:

```bash
kubectl apply -f common/00-namespaces.yaml
kubectl apply -f common/01-local-path-storageclass.yaml
kubectl apply -f common/02-metallb-address-pool.yaml
kubectl apply -f common/03-databases.yaml
kubectl apply -f common/04-applications.yaml
```

Notes:
- `common/02-metallb-address-pool.yaml` assumes MetalLB CRDs/controller are already installed.
- `common/01-local-path-storageclass.yaml` assumes the local-path provisioner is installed.
- Wait for databases and application Pods to become Ready before configuring external routing.

```bash
kubectl get pods -A
kubectl get svc -A
kubectl get pvc -A
```

## 2. Choose a routing track

| Track | Use case | Routing resources |
|---|---|---|
| Ingress host-based | `bank`, `shopping`, `payflow` each use a separate hostname | Standard Kubernetes Ingress |
| Ingress path-based | One `www.test.fintech.com` hostname, paths map to different app namespaces | F5 NGINX Mergeable Ingress (controller-specific) |
| Gateway API | Shared Gateway with HTTPRoutes; rewrite, weighted split, header match, redirect | GatewayClass, Gateway, HTTPRoute |

The two Ingress scenarios can coexist on the same controller because they use different hostnames. Likewise, the Gateway API baseline and additional scenarios can coexist because they use distinct paths/listeners. Avoid configuring the same hostname/listener/path on competing controllers unless DNS and external IP ownership are deliberately separated.

## 3. Ingress track — order of execution

1. Install F5 NGINX Ingress Controller:
   ```bash
   bash ingress/00-install/00-install-controller.sh
   ```
   Default values use one shared LoadBalancer IP (`192.168.56.240`). To use the original two-entrypoint setup with `.240` and `.241`, run:
   ```bash
   VALUES_FILE=ingress/00-install/01-f5-nginx-values-dual-entrypoints.yaml \
     bash ingress/00-install/00-install-controller.sh
   ```

2. Create self-signed TLS Secrets for local testing:
   ```bash
   bash ingress/01-tls/00-create-self-signed-tls.sh
   ```
   For production, use approved certificates/cert-manager/PKI instead.

3. Choose a scenario:
   - **Scenario A — host-based:** apply `ingress/02-host-based/01-direct-hosts-ingress.yaml`.
   - **Scenario B — path-based:** apply `ingress/03-path-based/01-shared-domain-master-minions.yaml`.

   Do not apply both scenarios for the same hostname/IP unless you have planned hostname ownership and DNS explicitly.

4. Validate using `ingress/04-validation/README.md`.

## 4. Gateway API track — order of execution

1. Check the Envoy Gateway compatibility matrix before installing:
   https://gateway.envoyproxy.io/news/releases/matrix/

   The earlier lab cluster was Kubernetes `v1.32.3`. Envoy Gateway `v1.8` supports Kubernetes 1.32 but reached EOL on 8 November 2026. The install script selects `v1.8.6` only as a legacy learning-lab fallback for Kubernetes 1.32. Do not use this EOL release in production. The currently maintained v1.10 line is tested with Kubernetes 1.34–1.37. Upgrade the cluster to a supported Kubernetes release before selecting a maintained Envoy Gateway version.

2. Install Envoy Gateway and Gateway API CRDs:
   ```bash
   bash gateway-api/00-install/00-install-envoy-gateway.sh
   ```

3. Create the TLS Secrets (reuse the common helper):
   ```bash
   bash ingress/01-tls/00-create-self-signed-tls.sh
   ```

4. Create the platform-owned GatewayClass and shared Gateway:
   ```bash
   kubectl apply -f gateway-api/01-base-gateway/01-gatewayclass-and-gateway.yaml
   kubectl get gatewayclass
   kubectl get gateway -n gateway-system
   ```

5. Choose the Gateway API routing baseline:
   - **Host-based:** three domains on the same Gateway IP:
     ```bash
     kubectl apply -f gateway-api/02-host-and-path-routing/00-host-based-httproutes.yaml
     ```
   - **Path-based:** one `www.test.fintech.com` hostname with three app paths:
     ```bash
     kubectl apply -f gateway-api/02-host-and-path-routing/01-fintech-shared-paths.yaml
     ```
   Both can coexist because their hostnames/listeners differ.

6. Apply additional scenarios individually:
   - URL rewrite:
     ```bash
     kubectl apply -f gateway-api/03-url-rewrite/01-banking-url-rewrite.yaml
     ```
   - Weighted 90/10 traffic split:
     ```bash
     kubectl apply -f gateway-api/04-weighted-traffic-split/01-demo-backends.yaml
     kubectl apply -f gateway-api/04-weighted-traffic-split/02-weighted-httproute.yaml
     ```
   - Header-based routing (requires the demo backends from the previous scenario):
     ```bash
     kubectl apply -f gateway-api/05-header-based-routing/01-header-route.yaml
     ```
   - HTTP to HTTPS redirect:
     ```bash
     kubectl apply -f gateway-api/06-http-to-https-redirect/01-redirect-httproute.yaml
     ```

7. Validate all routes and Gateway status using `gateway-api/07-validation/README.md`.

## 5. Important address and DNS notes

Default lab addresses in this archive:
- F5 NGINX Ingress Controller: `192.168.56.240` (single-LB profile).
- Envoy Gateway: `192.168.56.242` (configured in Gateway manifest).
- Optional F5 additional service address in dual-entrypoint profile: `192.168.56.241`.

Verify these IPs are free and within your MetalLB pool before applying. The Gateway address is requested in the Gateway resource; it is not guaranteed to be allocated unless the Envoy Gateway proxy Service and MetalLB configuration support it.

For Windows local testing, add the chosen hostname/IP mappings to:
`C:\Windows\System32\drivers\etc\hosts`

## 6. Uninstall / cleanup

Remove only the routing scenario you applied. Example:

```bash
kubectl delete -f gateway-api/02-host-and-path-routing/01-fintech-shared-paths.yaml
kubectl delete -f gateway-api/01-base-gateway/01-gatewayclass-and-gateway.yaml
```

For Ingress:

```bash
kubectl delete -f ingress/02-host-based/01-direct-hosts-ingress.yaml
kubectl delete -f ingress/03-path-based/01-shared-domain-master-minions.yaml
```

Uninstall the controller only after deleting its routing resources and confirming no other applications depend on it:

```bash
helm uninstall nginx-ingress -n nginx-ingress
helm uninstall eg -n envoy-gateway-system
```

Do not delete the common databases/PVCs unless you intentionally want to remove application data. A full reset is destructive and should be performed only on a disposable lab.

## 7. Official references

- Kubernetes Ingress: https://kubernetes.io/docs/concepts/services-networking/ingress/
- Gateway API: https://gateway-api.sigs.k8s.io/
- F5 NGINX Ingress Controller installation: https://docs.nginx.com/nginx-ingress-controller/installation/installing-nic/installation-with-helm/
- F5 Mergeable Ingress / cross-namespace configuration: https://docs.f5.com/nginx-ingress-controller/configuration/ingress-resources/cross-namespace-configuration/
- Envoy Gateway Helm installation: https://gateway.envoyproxy.io/docs/install/install-helm/
- Envoy Gateway URL rewrite: https://gateway.envoyproxy.io/docs/tasks/traffic/http-urlrewrite/
- Envoy Gateway weighted traffic splitting: https://gateway.envoyproxy.io/docs/tasks/traffic/http-traffic-splitting/
- Envoy Gateway compatibility matrix: https://gateway.envoyproxy.io/news/releases/matrix/

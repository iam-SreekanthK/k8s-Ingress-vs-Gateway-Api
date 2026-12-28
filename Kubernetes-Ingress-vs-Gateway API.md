# Kubernetes Ingress vs Gateway API — Simple Explanation

## 1. Why do we need Ingress or Gateway API?

In Kubernetes, applications usually run behind `ClusterIP` Services. A Service lets workloads communicate inside the cluster, but users outside the cluster need an entry point to reach those applications.

For example, our Fintech Lab has three applications:

- AureonBank
- ShopSphere
- PayFlow

We want users to access them using friendly HTTPS URLs instead of pod IP addresses or NodePorts.

An **Ingress** or a **Gateway API Gateway** provides the north-south entry point into the Kubernetes cluster. A controller such as F5 NGINX Ingress Controller or Envoy Gateway watches the Kubernetes routing resources and configures the actual proxy to handle traffic.

Typical request flow:

```text
User / Browser
      |
      | HTTPS request
      v
LoadBalancer IP (MetalLB)
      |
      v
Ingress Controller OR Gateway API data plane
      |
      v
Kubernetes Service
      |
      v
Application Pods
```

> Ingress and Gateway API are routing APIs. They do not, by themselves, provide the proxy/data plane. You need a compatible controller to implement the routing rules.


### Additional reasons for using a shared ingress entry point

Without an external traffic entry point, teams may expose applications through `NodePort` or separate `Service type: LoadBalancer` resources. These approaches can create operational challenges as the number of applications grows:

- Users may need node IP addresses and ports instead of friendly HTTPS domain names.
- Individual cloud Load Balancers can duplicate infrastructure and increase cost.
- TLS certificates and HTTPS configuration may be repeated across applications.
- Centralised hostname-based and path-based routing, security controls and traffic policies become harder to manage.
- Each additional entry point adds infrastructure to monitor, secure and maintain.

A compatible Ingress Controller or Gateway data plane provides the proxy that processes traffic. The Ingress or Gateway API resources describe the routing rules; they do not themselves process network traffic or automatically guarantee a shared cloud Load Balancer.

| Component | Responsibility |
|---|---|
| Cloud Load Balancer / external IP | Makes the cluster entry point reachable from outside |
| Ingress Controller or Gateway data plane | Receives traffic and applies routing rules |
| Ingress or `HTTPRoute` resource | Declares which hostname/path should reach which Service |
| Kubernetes Service | Provides stable access to application Pods |


---

## 2. What is Kubernetes Ingress?

**Ingress** is a Kubernetes API resource used to define HTTP and HTTPS routing from outside the cluster to Services inside the cluster.

It commonly supports:

- Host-based routing: send requests for one hostname to a Service.
- Path-based routing: send different URL paths to different Services.
- TLS termination: terminate HTTPS at the ingress controller.
- Controller-specific features through annotations and configuration.

### Example

Suppose we want three applications to use separate hostnames:

| URL | Destination Service |
|---|---|
| `https://www.test.aureonbank.com` | `banking-ui` |
| `https://www.test.shopsphere.com` | `shopping-ui` |
| `https://www.test.payflow.com` | `payments-ui` |

An Ingress resource defines the host and backend Service mapping. The F5 NGINX Ingress Controller watches that resource and configures NGINX to route requests.

### Simple Ingress example

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: aureonbank-ingress
  namespace: banking
spec:
  ingressClassName: nginx
  rules:
    - host: www.test.aureonbank.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: banking-ui
                port:
                  number: 80
```

This example assumes an Ingress controller with the `nginx` IngressClass is installed and configured.

---

## 2.1. Infrastructure cost optimisation: multiple domains through one Load Balancer

A major benefit of a shared Ingress Controller or Gateway is that multiple application domains can often use one external Load Balancer instead of provisioning a separate Load Balancer for every application.

For example, an organisation may have:

- `bank.company.com`
- `payments.company.com`
- `shopping.company.com`

### Without a shared Ingress entry point

If each application is exposed using its own `Service type: LoadBalancer`, the cloud provider may provision a separate Load Balancer for each application.

```text
                         Internet
                            |
              +-------------+-------------+
              |             |             |
              v             v             v
          Load Balancer  Load Balancer  Load Balancer
             LB-1           LB-2           LB-3
              |             |             |
              v             v             v
          Banking SVC   Payments SVC   Shopping SVC
              |             |             |
              v             v             v
          Banking Pods  Payments Pods  Shopping Pods
```

| Application | Load Balancer | Illustrative public IP |
|---|---|---|
| Banking | LB-1 | 20.10.10.1 |
| Payments | LB-2 | 20.10.10.2 |
| Shopping | LB-3 | 20.10.10.3 |

This can result in multiple Load Balancer hourly charges, capacity or processing charges, and public IPv4 address charges where applicable.

### With a shared Ingress Controller

Instead, expose the Ingress Controller through one shared cloud Load Balancer. Point all application domains to that same Load Balancer address.

```text
                         Internet
                            |
                            v
                  Shared Cloud Load Balancer
                       One entry point
                            |
                            v
                 NGINX Ingress Controller
                            |
              +-------------+-------------+
              |             |             |
              v             v             v
       bank.company.com payments.company.com shopping.company.com
              |             |             |
              v             v             v
         Banking SVC   Payments SVC   Shopping SVC
              |             |             |
              v             v             v
         Banking Pods  Payments Pods  Shopping Pods
```

| Domain | External entry point | Routing destination |
|---|---|---|
| `bank.company.com` | Same Load Balancer | Banking Service |
| `payments.company.com` | Same Load Balancer | Payments Service |
| `shopping.company.com` | Same Load Balancer | Shopping Service |

### How does the Ingress Controller identify the application?

1. DNS records for all application domains point to the same Load Balancer address.
2. The browser connects to the shared address and sends an HTTPS request.
3. During TLS negotiation, SNI identifies the requested hostname so the appropriate certificate can be selected.
4. The HTTP request carries the hostname in its `Host` header (or `:authority` for HTTP/2 and HTTP/3).
5. The Ingress Controller matches the hostname and path against its routing rules.
6. It forwards the request to the matching Kubernetes Service.
7. The Service forwards traffic to the application Pods.

The Load Balancer provides the external entry point. The Ingress Controller performs application-level routing. These are separate responsibilities.

### AWS Application Load Balancer (ALB) cost considerations

For HTTP/HTTPS domain-based routing on AWS, an Application Load Balancer (ALB) is a relevant option.

AWS ALB pricing generally includes:

| Cost component | Explanation |
|---|---|
| ALB running cost | Charged per hour while the ALB is running |
| Load Balancer Capacity Units (LCUs) | Based on dimensions such as new connections, active connections, processed bytes and rule evaluations |
| Public IPv4 addresses | Applicable public IPv4 address charges |
| Data transfer | Applicable data transfer charges |

An illustrative AWS pricing example for US East (N. Virginia) uses an ALB hourly price of `$0.0225` and an LCU price of `$0.008` per LCU-hour. With 10 LCUs, the estimated ALB and LCU cost for 730 hours is:

`($0.0225 + (10 × $0.008)) × 730 = $74.825`

That is approximately **$74.83 per month**, before applicable public IPv4, data transfer and other charges. This is an example only, not a quote or a universal AWS price. Verify current pricing for the intended AWS region and workload.

### Illustrative comparison for 20 applications

Assume each application would otherwise have its own ALB, and compare only the ALB hourly base charge using `$0.0225` per hour and 730 hours per month.

| Architecture | ALB count | Monthly ALB base charge |
|---|---:|---:|
| Individual ALB per application | 20 | `$328.50` |
| One shared ALB | 1 | `$16.43` |
| Illustrative base-charge difference | 19 fewer | `$312.08` |

This comparison excludes LCUs, public IPv4, data transfer, WAF, other services and architecture-specific costs. A shared ALB does not make application traffic free: LCU consumption grows with workload, and AWS limits and capacity must be considered.

### AWS implementation: IngressGroup

The AWS Load Balancer Controller supports sharing an ALB across multiple Kubernetes Ingress resources using **IngressGroup**.

Example annotation:

```yaml
metadata:
  annotations:
    alb.ingress.kubernetes.io/group.name: shared-platform-alb
```

Multiple application Ingress resources can join the same group:

```text
Ingress: banking
  group.name: shared-platform-alb
  host: bank.company.com
          |
Ingress: payments
  group.name: shared-platform-alb
  host: payments.company.com
          |
Ingress: shopping
  group.name: shared-platform-alb
  host: shopping.company.com
          |
          v
       Shared AWS ALB
```

The AWS Load Balancer Controller combines the rules from the group into one ALB, subject to controller behaviour and AWS limits. Carefully control who can join or modify a shared IngressGroup: AWS warns that users able to add or modify group Ingress resources may influence the shared ALB rules.

Official documentation: [AWS Load Balancer Controller — IngressGroup](https://kubernetes-sigs.github.io/aws-load-balancer-controller/latest/guide/ingress/annotations/#ingressgroup).

### How Gateway API fits this cost model

Gateway API can also provide a shared entry point:

- The platform team manages the shared `Gateway` and its listeners.
- Application teams create their own `HTTPRoute` resources.
- The Gateway controller and its data plane process the traffic.

However, the actual cloud Load Balancer provisioning and sharing behaviour depends on the selected Gateway controller and its AWS integration. Do not assume every Gateway implementation creates or shares an ALB in the same way.

### Production considerations

Sharing an external Load Balancer can reduce duplicated infrastructure, but it introduces a shared dependency. Consider:

- **High availability:** Use multiple Availability Zones where supported, health checks and sufficient controller/data-plane replicas.
- **TLS:** Use SNI-based certificate selection for multiple HTTPS domains and automate certificate renewal.
- **Security:** Restrict which namespaces and teams can attach routes or join shared groups. Apply RBAC and admission policies.
- **Capacity:** Monitor connections, throughput, latency, errors, LCU consumption and routing-rule limits.
- **Failure domains:** A shared entry point can increase the blast radius of an outage or configuration error. Keep separate Load Balancers for applications that need independent security, regulatory or availability boundaries.
- **Cost validation:** Compare total expected costs, including LCUs, public IPv4, data transfer and any WAF or other services—not only the hourly Load Balancer charge.

**Key point:** Multiple domains do not inherently require multiple Load Balancers. A properly designed shared Ingress or Gateway entry point can route multiple domains to different Kubernetes applications through one external Load Balancer, subject to capacity, security, availability and controller constraints.

---


---

## 3. What is Kubernetes Gateway API?

**Gateway API** is a newer, extensible Kubernetes API family for managing traffic into and within a cluster. It provides a more structured model that separates infrastructure ownership from application routing.

The main resources are:

| Resource | Simple meaning | Typical owner |
|---|---|---|
| `GatewayClass` | Identifies the type of Gateway controller that will manage Gateways | Platform / infrastructure team |
| `Gateway` | Defines the traffic entry point, listeners, ports, protocols and TLS configuration | Platform / infrastructure team |
| `HTTPRoute` | Defines hostname/path matching and the backend Service | Application team |
| `ReferenceGrant` | Allows selected cross-namespace references where required | Resource-owning team |

A Gateway API controller, such as Envoy Gateway, watches these resources and configures its proxy data plane.

### How the resources connect

```text
GatewayClass
    |
    | selects controller
    v
Gateway
    |
    | defines listener: HTTPS :443
    | owns TLS certificate configuration
    v
HTTPRoute
    |
    | matches hostname and path
    v
Kubernetes Service
    |
    v
Application Pods
```

### Example for the Fintech Lab

The platform team creates one shared HTTPS Gateway:

- Hostname: `www.test.fintech.com`
- Listener: HTTPS on port `443`
- TLS Secret: `fintech-tls`
- External IP: `192.168.56.242`

Application teams create their own HTTPRoutes:

| Application | HTTPRoute path | Backend Service |
|---|---|---|
| AureonBank | `/aureonbank` | `banking-ui:80` |
| ShopSphere | `/shopsphere` | `shopping-ui:80` |
| PayFlow | `/payflow` | `payments-ui:80` |

The resulting URLs are:

- `https://www.test.fintech.com/aureonbank/`
- `https://www.test.fintech.com/shopsphere/`
- `https://www.test.fintech.com/payflow/`

The HTTPRoute sends the matching request to the application's UI Service. In this lab, the frontend NGINX configuration is responsible for handling its application prefix and forwarding API requests to the relevant API Service.

---

## 4. Ingress vs Gateway API — Difference table

| Feature | Kubernetes Ingress | Gateway API |
|---|---|---|
| API model | One main resource: `Ingress` | Multiple resources: `GatewayClass`, `Gateway`, `HTTPRoute` and others |
| Main purpose | HTTP/HTTPS routing into the cluster | Extensible traffic management for ingress and other traffic patterns |
| Ownership model | Often platform and application configuration is combined in one Ingress | Separates infrastructure entry-point configuration from application routes |
| Host-based routing | Supported | Supported |
| Path-based routing | Supported | Supported |
| TLS termination | Supported; controller configuration may vary | Supported through Gateway listeners and TLS configuration |
| Controller selection | `IngressClass` | `GatewayClass` |
| Multiple teams | Often requires controller-specific conventions, permissions and annotations | Designed with explicit role separation and cross-namespace attachment controls |
| Cross-namespace routing | Often controller-specific | Supported through defined attachment and reference mechanisms, subject to policy |
| Extensibility | More limited; advanced features often rely on annotations | Designed for extension and additional route types |
| Traffic splitting | Not part of the core Ingress API; usually controller-specific | Supports features such as weighted backend references where implemented |
| TCP / UDP routing | Not covered by the core Ingress API | Supports additional route types such as `TCPRoute` and `UDPRoute` when supported by the controller and installed API channel |
| Standardization | Stable Kubernetes API, but many advanced features are controller-specific | Standardized API model with conformance profiles and implementation-dependent feature support |
| Learning curve | Simpler for basic HTTP routing | More resources and concepts to learn |
| Migration | Existing Ingress resources can continue to work | Can be adopted alongside Ingress and migrated progressively |
| Controller required? | Yes | Yes |

---

## 5. Why can Gateway API be better?

Gateway API is often a better choice for larger platforms, multiple application teams and more complex traffic-management requirements.

### 5.1 Clear separation of responsibilities

With Ingress, teams commonly put host/path rules and controller-specific configuration together in an Ingress resource.

With Gateway API, responsibilities can be separated:

- **Platform team:** owns GatewayClass, Gateway, listener ports, TLS and shared entry-point policy.
- **Application team:** owns HTTPRoute rules for its application.
- **Security/platform governance:** controls which namespaces may attach routes and which cross-namespace references are allowed.

This reduces the need for every application team to change shared infrastructure configuration.

### 5.2 Better multi-team model

Imagine a company has 50 application teams.

The platform team can provide approved shared Gateways. Each application team can manage its own HTTPRoutes, subject to the Gateway listener's namespace attachment policy.

This gives teams more independence while keeping control of the shared entry point with the platform team.

### 5.3 More expressive traffic management

Gateway API has a richer standard API model. Depending on the controller and supported feature level, it can support:

- Weighted traffic splitting.
- Header and query matching.
- Request redirects and URL rewrites.
- Multiple route protocols.
- More explicit listener and route attachment rules.

Do not assume every controller implements every feature. Always check the controller's supported Gateway API features and conformance level.

### 5.4 Less dependence on annotations for standard features

Ingress controllers often expose advanced capabilities through vendor-specific annotations. These can differ between controllers and make migration harder.

Gateway API defines more traffic features in structured resources and fields. Controllers can still provide extensions, but common routing configuration is less dependent on vendor-specific annotations.

### 5.5 More explicit infrastructure and application boundaries

A Gateway can be managed as shared infrastructure, while HTTPRoutes can be managed by application teams in their own namespaces.

For a DevSecOps platform, this is useful for:

- Standardized TLS configuration.
- Centralized entry-point governance.
- Namespace-based route attachment policies.
- Team-owned application routing.
- Consistent platform templates and GitOps workflows.

---

## 6. Is Gateway API always better?

No. Gateway API is more capable and extensible, but it is not automatically the best choice for every cluster.

| Situation | Sensible choice |
|---|---|
| Small cluster with a few basic HTTP routes | Ingress may be sufficient |
| Existing Ingress controller is stable and meets requirements | Keep Ingress; avoid migration without a business reason |
| Many application teams share platform-managed entry points | Gateway API is worth considering |
| Need richer standard traffic routing | Gateway API, after checking controller support |
| Existing controller has required features only through annotations | Compare the controller's Gateway API support before migrating |
| Team has limited operational capacity | Prefer the solution the team can securely operate and troubleshoot |

Ingress remains a valid Kubernetes API. Gateway API does not make existing Ingress resources obsolete, and there is no requirement to migrate every application.

---

## 7. How this works in our Fintech Lab

We have two alternative implementations.

### Option A — F5 NGINX Ingress

```text
Windows Browser
      |
      | DNS / hosts file
      v
192.168.56.240 or 192.168.56.241
      |
      v
F5 NGINX Ingress Controller
      |
      +------ www.test.aureonbank.com --> banking-ui
      |
      +------ www.test.shopsphere.com --> shopping-ui
      |
      +------ www.test.payflow.com ----> payments-ui
      |
      +------ www.test.fintech.com
                    |
                    +-- /aureonbank --> banking-ui
                    +-- /shopsphere --> shopping-ui
                    +-- /payflow ----> payments-ui
```

### Option B — Envoy Gateway

```text
Windows Browser
      |
      | www.test.fintech.com
      v
192.168.56.242 (MetalLB)
      |
      v
Envoy Proxy data plane
      |
      | configured by Envoy Gateway controller
      v
Gateway: fintech-gateway
      |
      +-- HTTPRoute: banking namespace
      |       /aureonbank --> banking-ui:80
      |
      +-- HTTPRoute: shopping namespace
      |       /shopsphere --> shopping-ui:80
      |
      +-- HTTPRoute: payments namespace
              /payflow --> payments-ui:80
```

### Lab resource ownership example

| Resource | Namespace | Responsibility |
|---|---|---|
| `GatewayClass/envoy-gateway` | Cluster-scoped | Platform team |
| `Gateway/fintech-gateway` | `gateway-system` | Platform team |
| `Secret/fintech-tls` | `gateway-system` | Platform/security team |
| `HTTPRoute/aureonbank-shared` | `banking` | AureonBank application team |
| `HTTPRoute/shopsphere-shared` | `shopping` | ShopSphere application team |
| `HTTPRoute/payflow-shared` | `payments` | PayFlow application team |

The Gateway listener in this lab allows routes from all namespaces. In a real shared cluster, use a more restrictive namespace attachment policy and grant only the intended namespaces access.

---

## 8. Important components: controller vs data plane

These terms are easy to confuse:

| Component | Responsibility |
|---|---|
| Gateway API CRDs | Register Gateway API resource types in Kubernetes |
| Envoy Gateway controller | Watches Gateway API resources and configures Envoy proxy resources |
| GatewayClass | Selects the controller implementation |
| Gateway | Defines the shared entry point and listeners |
| HTTPRoute | Defines application request matching and backend destinations |
| Envoy proxy | Receives and forwards actual network traffic |
| MetalLB | Provides an external IP for a LoadBalancer Service in this bare-metal lab |

Installing Gateway API CRDs alone does not make traffic routing work. You also need a compatible Gateway controller and its data plane.

---

## 9. Recommendation

For learning and for a platform serving multiple application teams, **Gateway API is a strong direction** because it provides a clearer ownership model and a richer standardized traffic-routing API.

For the current Fintech Lab:

1. Keep the existing F5 NGINX Ingress setup available for comparison.
2. Use Envoy Gateway with the separate MetalLB address `192.168.56.242`.
3. Keep the Gateway and TLS configuration in `gateway-system`.
4. Keep each application's HTTPRoute in its application namespace.
5. Test application UI assets and API paths, not only the initial HTTP response.
6. Do not remove the existing Ingress controller until you have confirmed that no other workloads depend on it.

**Version note for this lab:** The cluster described in the execution guide is Kubernetes `v1.32.3`. Envoy Gateway `v1.8.6` is compatible with that Kubernetes release line, but the v1.8 line reached end of life on 8 November 2026. Use it only for this isolated learning lab. For a maintained deployment, upgrade Kubernetes to a version supported by a currently maintained Envoy Gateway release and select a matching release from the official compatibility matrix.


---

# Easy-to-Remember Notes: Ingress vs Gateway API

This section is a quick revision guide. The earlier sections provide the detailed explanation and architecture examples.

## 1. Gateway API — what problem does it solve?

Gateway API solves the same core problem as Kubernetes Ingress: **north-south traffic**, meaning traffic coming from outside the Kubernetes cluster and entering the cluster to reach application Services.

```text
External users / Internet
          |
          | North-South traffic
          v
  Load Balancer / External IP
          |
          v
 Ingress Controller OR Gateway data plane
          |
          v
   Kubernetes Service
          |
          v
    Application Pods
```

Ingress and Gateway API are Kubernetes routing APIs. A compatible controller and proxy/data plane are required to implement the routing.

## 2. Drawbacks and limitations commonly encountered with Ingress

There are multiple Ingress Controller implementations, for example:

- NGINX Ingress Controller
- Kong Ingress Controller
- HAProxy Ingress
- Traefik

The core Kubernetes Ingress API covers common HTTP/HTTPS host and path routing. Advanced capabilities are often provided by the individual controller and may be configured through annotations or controller-specific resources.

### A. Controller-specific annotations and configuration

Advanced capabilities may require controller-specific annotations, policies or extensions, for example:

- Rate limiting
- HTTP-to-HTTPS redirects
- URL rewrites
- Canary releases and traffic splitting
- Weighted routing
- Authentication and access policies
- WAF integration

**Important accuracy note:** These capabilities are not all standard Ingress features, and they are not all implemented as annotations by every controller. WAF and DDoS protection are commonly provided by dedicated cloud, edge or security services; an Ingress Controller alone should not be assumed to provide full WAF or DDoS protection.

Because annotation names, behaviour and support vary between controllers, configuration can be harder to standardise and move between implementations.

### B. Separation of responsibilities can be less clear

A common Ingress operating model places application host/path routing and controller-specific configuration in the same Ingress resource. Depending on the organisation's conventions and RBAC, platform and application teams may both need to coordinate changes to that resource.

A typical responsibility split is:

- **Platform/cluster team:** installs and manages the Ingress Controller and `IngressClass`, and governs shared infrastructure.
- **Application/DevOps team:** maintains application Ingress rules that map hostnames and paths to backend Services.

This separation can be implemented with RBAC and team conventions, but it is not as explicitly modelled by the Ingress API itself.


## 3. Ingress Controller installation — step by step (Fintech Lab)

This example uses the **F5 NGINX Ingress Controller** Helm chart, matching the controller used in the Fintech Lab examples. Do not confuse it with the community `ingress-nginx` controller; they are separate projects with different Helm charts, annotations and configuration.

The example uses chart version `2.9.2` as a reproducible lab pin. Before production use, check the currently maintained chart/controller release, its Kubernetes compatibility and the vendor's upgrade guidance.

### Step 0 — Check prerequisites

You need:

- A working Kubernetes cluster and `kubectl` context.
- Helm installed.
- Permissions to create namespaces, Deployments, Services, Ingress resources and cluster-scoped IngressClass resources.
- A LoadBalancer implementation. A cloud cluster may provision a cloud Load Balancer; a bare-metal lab can use MetalLB.
- Three application namespaces and their backend Services.

Check the cluster and tools:

```bash
kubectl config current-context
kubectl get nodes
kubectl version
helm version
```

Check the application Services and endpoints:

```bash
kubectl get svc -n banking
kubectl get svc -n shopping
kubectl get svc -n payments
kubectl get endpoints -n banking
kubectl get endpoints -n shopping
kubectl get endpoints -n payments
```

For this example, the expected backend Services are:

| Namespace | Service | Port |
|---|---|---:|
| `banking` | `banking-ui` | `80` |
| `shopping` | `shopping-ui` | `80` |
| `payments` | `payments-ui` | `80` |

Create the namespaces if they do not already exist:

```bash
kubectl create namespace banking
kubectl create namespace shopping
kubectl create namespace payments
```

Do not recreate namespaces that already contain your applications.

### Step 1 — Add the F5 NGINX Helm repository

```bash
helm repo add nginx-stable https://helm.nginx.com/stable
helm repo update
helm search repo nginx-stable/nginx-ingress --versions
```

### Step 2 — Install the F5 NGINX Ingress Controller

Install the controller into its own namespace and expose its Service as `LoadBalancer`:

```bash
helm install nginx-ingress nginx-stable/nginx-ingress \
  --version 2.9.2 \
  --namespace nginx-ingress \
  --create-namespace \
  --set controller.service.type=LoadBalancer \
  --set controller.ingressClass.name=nginx
```

The Helm chart installs the controller and creates/configures the IngressClass. The controller watches Ingress resources that select this class and configures NGINX to route requests.

> In a cloud cluster, `Service type: LoadBalancer` normally asks the cloud integration to provision a Load Balancer. In a bare-metal lab, MetalLB can assign an external IP. The Ingress resource itself does not allocate a separate Load Balancer IP.

### Step 3 — Verify the controller and IngressClass

Wait for the controller Deployment:

```bash
kubectl wait \
  --namespace nginx-ingress \
  --timeout=5m \
  --for=condition=Available \
  deployment --all
```

Deployment names can vary by Helm release/chart version. If the command reports that the Deployment was not found, discover the actual name:

```bash
kubectl get deployments -n nginx-ingress
kubectl get pods -n nginx-ingress
```

Check the IngressClass and controller Service:

```bash
kubectl get ingressclass
kubectl describe ingressclass nginx
kubectl get svc -n nginx-ingress
```

Wait until the controller Service has an external IP or hostname:

```bash
kubectl get svc -n nginx-ingress -w
```

Record the assigned address. In a MetalLB lab, confirm it is from the configured address pool.

### Step 4 — Create an Ingress resource for AureonBank

Save as `banking-ingress.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: aureonbank-ingress
  namespace: banking
spec:
  ingressClassName: nginx
  rules:
    - host: www.test.aureonbank.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: banking-ui
                port:
                  number: 80
```

Apply it:

```bash
kubectl apply -f banking-ingress.yaml
```

### Step 5 — Create an Ingress resource for ShopSphere

Save as `shopping-ingress.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: shopsphere-ingress
  namespace: shopping
spec:
  ingressClassName: nginx
  rules:
    - host: www.test.shopsphere.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: shopping-ui
                port:
                  number: 80
```

Apply it:

```bash
kubectl apply -f shopping-ingress.yaml
```

### Step 6 — Create an Ingress resource for PayFlow

Save as `payments-ingress.yaml`:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: payflow-ingress
  namespace: payments
spec:
  ingressClassName: nginx
  rules:
    - host: www.test.payflow.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: payments-ui
                port:
                  number: 80
```

Apply it:

```bash
kubectl apply -f payments-ingress.yaml
```

### Step 7 — Understand how the three domains share one Load Balancer

All three Ingress resources select the same `IngressClass` (`nginx`). They are handled by the same NGINX Ingress Controller and, in this deployment, share the controller's external LoadBalancer Service.

```text
                     Internet / Browser
                             |
             +---------------+---------------+
             |               |               |
             v               v               v
 www.test.aureonbank.com  www.test.shopsphere.com  www.test.payflow.com
             |               |               |
             +---------------+---------------+
                             |
                             v
                 One external Load Balancer IP
                             |
                             v
                 F5 NGINX Ingress Controller
                             |
              +--------------+--------------+
              |              |              |
              v              v              v
        banking-ingress  shopping-ingress  payflow-ingress
              |              |              |
              v              v              v
         banking-ui     shopping-ui     payments-ui
              |              |              |
              v              v              v
          Banking Pods   Shopping Pods   Payments Pods
```

The DNS records for all three hostnames must point to the same Load Balancer address (or hostname). The controller uses the requested hostname to select the matching Ingress rule and backend Service.

Check the resources:

```bash
kubectl get ingress -A
kubectl describe ingress aureonbank-ingress -n banking
kubectl describe ingress shopsphere-ingress -n shopping
kubectl describe ingress payflow-ingress -n payments
```

### Step 8 — Configure DNS or local hosts-file entries

In a real environment, create DNS records so all three hostnames resolve to the controller's external Load Balancer address.

For a local Windows lab, you can add entries to the hosts file as Administrator:

`C:\\Windows\\System32\\drivers\\etc\\hosts`

Example (replace the IP with the actual address assigned to the controller Service):

```text
192.168.56.240  www.test.aureonbank.com
192.168.56.240  www.test.shopsphere.com
192.168.56.240  www.test.payflow.com
```

A hosts-file entry is only for local testing; it does not create public DNS records.

### Step 9 — Test host-based routing

Replace the example IP with the actual external IP:

```bash
curl -i -H "Host: www.test.aureonbank.com" http://192.168.56.240/
curl -i -H "Host: www.test.shopsphere.com" http://192.168.56.240/
curl -i -H "Host: www.test.payflow.com" http://192.168.56.240/
```

You should receive the response from the corresponding application. Also test frontend assets and API paths, not only the initial HTML response.

### Step 10 — Optional HTTPS configuration

For HTTPS, create a TLS Secret in **each application namespace** (or use your organisation's approved certificate automation and secret distribution approach). A Kubernetes TLS Secret referenced by an Ingress must be in the same namespace as that Ingress.

Example for Banking, assuming you have the certificate and private key files:

```bash
kubectl create secret tls aureonbank-tls \
  --cert=tls.crt \
  --key=tls.key \
  -n banking
```

Add the following `tls` block to the `spec` of `banking-ingress.yaml`:

```yaml
  tls:
    - hosts:
        - www.test.aureonbank.com
      secretName: aureonbank-tls
```

Repeat with the appropriate certificate Secret and hostname in the `shopping` and `payments` namespaces. Apply the updated Ingress resources:

```bash
kubectl apply -f banking-ingress.yaml
kubectl apply -f shopping-ingress.yaml
kubectl apply -f payments-ingress.yaml
```

The certificate must be valid for the hostname. For production, automate issuance and renewal and protect private keys.

### Step 11 — Troubleshoot Ingress if traffic does not reach the application

```bash
kubectl get pods -n nginx-ingress
# First discover the actual Deployment name:
kubectl get deployments -n nginx-ingress

# Then use that name, for example:
kubectl logs -n nginx-ingress deployment/<deployment-name>
kubectl get ingressclass
kubectl get ingress -A
kubectl get svc -n nginx-ingress
kubectl get endpoints -n banking
kubectl get endpoints -n shopping
kubectl get endpoints -n payments
```

If a Deployment name differs, use `kubectl get deployments -n nginx-ingress` and substitute the actual name in the logs command.

Check the following:

- Is the Ingress Controller Pod Ready?
- Does `IngressClass/nginx` exist?
- Does every Ingress set `spec.ingressClassName: nginx`?
- Do the hostnames match the DNS/hosts-file entries?
- Do the backend Service names and ports match the actual Services?
- Do the backend Services have ready endpoints?
- Does the controller Service have an external IP?
- Are firewall rules, security groups and network policies allowing the traffic?
- For HTTPS, is the TLS Secret present in the same namespace and does its certificate cover the hostname?

**Remember:** One controller Service of type `LoadBalancer` can serve many Ingress resources and hostnames. The number of Ingress YAML resources does not automatically equal the number of cloud Load Balancers.

---

## 3. How Gateway API improves the model

Gateway API provides a more structured resource model and clearer separation between infrastructure configuration and application routing.

The three core resources that graduated to `v1` in the Gateway API v1.0 release on **31 October 2023** are:

| Resource | Easy way to remember | Typical responsibility |
|---|---|---|
| `GatewayClass` | Which Gateway controller implementation manages this class? | Platform/cluster team |
| `Gateway` | Where does traffic enter, and which listeners/TLS settings are exposed? | Usually platform/cluster team |
| `HTTPRoute` | Which hostname/path should go to which backend Service? | Application/DevOps team |

**Correction to remember:** The `GatewayClass` selects the controller through its `controllerName`. A `Gateway` is created from a `GatewayClass` and defines listeners and entry-point configuration. Application teams normally attach `HTTPRoute` resources to an approved `Gateway`; they do not select the controller by choosing a Gateway resource themselves.

```text
GatewayClass
  |  controllerName selects the Gateway controller
  v
Gateway
  |  listeners, ports, hostname, TLS
  v
HTTPRoute
  |  hostname/path matches and backend Service
  v
Kubernetes Service
  |
  v
Application Pods
```

Gateway API standardises more routing behaviour in structured resources. However, advanced features still depend on the controller's implementation and supported conformance level. Do not assume Gateway API automatically provides every WAF, DDoS, rate-limiting or security feature.

## 4. Envoy Gateway installation — step by step

The following is a learning-lab workflow using the Envoy Gateway Helm chart. The requested `v1.6.1` version is kept as an explicit version pin for reproducibility, not as a recommendation for a new production deployment. The Envoy Gateway v1.6 documentation line is marked End of Life; check the current compatibility matrix and choose a maintained release for production.

### Step 0 — Check prerequisites

You need:

- A working Kubernetes cluster and a working `kubectl` context.
- Helm installed.
- Permissions to create CRDs, cluster-scoped resources, namespaces, Deployments, Services and RBAC resources.
- A LoadBalancer implementation. In a cloud cluster this may be provided by the cloud integration; in a bare-metal lab, MetalLB can provide LoadBalancer IPs.
- An IP address from the MetalLB pool if you want to expose the Gateway using a specific lab IP.

Check the cluster and tools:

```bash
kubectl config current-context
kubectl get nodes
kubectl version
helm version
```

Check that the intended LoadBalancer implementation is available:

```bash
kubectl get pods -A
kubectl get svc -A
```

For a MetalLB-based lab, also check its controller and speaker pods and confirm that the requested IP belongs to an advertised address pool.

### Step 1 — Install Envoy Gateway and its CRDs

The Envoy Gateway Helm chart's default installation installs the Gateway API CRDs and Envoy Gateway CRDs along with the controller. Therefore, for a normal fresh lab installation, a separate Gateway API CRD installation command is not required.

```bash
helm install eg oci://docker.io/envoyproxy/gateway-helm \
  --version v1.6.1 \
  -n envoy-gateway-system \
  --create-namespace
```

If Gateway API CRDs are already managed by the Kubernetes provider or another platform team, do not blindly install a second copy. First verify that their version and channel are compatible with the selected Envoy Gateway release. Follow the controller's documented procedure for using externally managed CRDs.

### Step 2 — Wait for the Envoy Gateway controller

```bash
kubectl wait \
  --timeout=5m \
  -n envoy-gateway-system \
  deployment/envoy-gateway \
  --for=condition=Available
```

Check the controller and namespace:

```bash
kubectl get pods -n envoy-gateway-system
kubectl get deployments -n envoy-gateway-system
kubectl get crds | grep gateway
```

You should see the Envoy Gateway controller available and the required Gateway API CRDs registered.

### Step 3 — Create a GatewayClass

The `GatewayClass` identifies the controller implementation that manages Gateways of this class. For Envoy Gateway, the controller name used in its quickstart examples is `gateway.envoyproxy.io/gatewayclass-controller`.

Save as `gatewayclass.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: GatewayClass
metadata:
  name: envoy-gateway
spec:
  controllerName: gateway.envoyproxy.io/gatewayclass-controller
```

Apply and check:

```bash
kubectl apply -f gatewayclass.yaml
kubectl get gatewayclass
kubectl describe gatewayclass envoy-gateway
```

The GatewayClass is cluster-scoped and is normally managed by the platform/cluster team.

### Step 4 — Create a shared Gateway

The platform team creates a Gateway that uses the approved GatewayClass. It defines the listener(s), protocol, port, hostname policy and, for HTTPS, TLS configuration.

Example HTTP listener for a lab:

Save as `gateway.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: Gateway
metadata:
  name: fintech-gateway
  namespace: gateway-system
spec:
  gatewayClassName: envoy-gateway
  listeners:
    - name: http
      protocol: HTTP
      port: 80
      allowedRoutes:
        namespaces:
          from: Selector
          selector:
            matchLabels:
              gateway-access: enabled
```

Create the namespace and label only the namespaces that are permitted to attach routes:

```bash
kubectl create namespace gateway-system
kubectl label namespace banking gateway-access=enabled
kubectl label namespace shopping gateway-access=enabled
kubectl label namespace payments gateway-access=enabled
kubectl apply -f gateway.yaml
```

The namespace selector is an example governance boundary. Adjust it to the organisation's namespace and team model. For HTTPS, configure an HTTPS listener on port `443` and a valid TLS certificate reference in the Gateway's namespace; do not expose production applications over plain HTTP unless that is an intentional, protected design.

### Step 5 — Create an HTTPRoute for each application

Application teams create routes in their own namespaces and attach them to the approved shared Gateway.

Example for the Banking application, saved as `banking-httproute.yaml`:

```yaml
apiVersion: gateway.networking.k8s.io/v1
kind: HTTPRoute
metadata:
  name: banking-route
  namespace: banking
spec:
  parentRefs:
    - name: fintech-gateway
      namespace: gateway-system
  hostnames:
    - bank.company.com
  rules:
    - matches:
        - path:
            type: PathPrefix
            value: /
      backendRefs:
        - name: banking-ui
          port: 80
```

Apply the route:

```bash
kubectl apply -f banking-httproute.yaml
```

Create equivalent `HTTPRoute` resources for Payments and Shopping, changing the namespace, hostname and backend Service name/port.

The backend Service must already exist in the same namespace as the route unless an explicitly permitted cross-namespace reference is configured. The Gateway listener's `allowedRoutes` policy must also allow the route's namespace.

### Step 6 — Check Gateway and route status

```bash
kubectl get gatewayclass
kubectl get gateway -A
kubectl get httproute -A
kubectl describe gateway fintech-gateway -n gateway-system
kubectl describe httproute banking-route -n banking
```

Check the Gateway and HTTPRoute status conditions. Look for conditions such as `Accepted` and `Programmed` on the Gateway, and `Accepted` and `ResolvedRefs` on the HTTPRoute. A resource existing in Kubernetes does not by itself prove that the controller has programmed it successfully.

### Step 7 — Find the external address

Envoy Gateway provisions a proxy/data-plane Service for the Gateway. Check Services and the Gateway's reported address:

```bash
kubectl get svc -A
kubectl get gateway fintech-gateway -n gateway-system \
  -o jsonpath='{.status.addresses}'
```

Wait for an external address to be assigned. In a MetalLB lab, confirm that the address comes from the configured pool. If you require a particular MetalLB IP, configure the Envoy proxy Service/Gateway address according to the Envoy Gateway and MetalLB version-specific documentation; do not assume that creating the Gateway alone guarantees a particular IP.

### Step 8 — Test routing

For a lab, test the Gateway address with the required hostname. Replace `GATEWAY_IP` with the actual address reported by the Gateway:

```bash
curl -i -H "Host: bank.company.com" http://GATEWAY_IP/
```

For HTTPS, configure DNS or a local hosts-file entry for the hostname and test with a trusted certificate. For a temporary test where DNS is not configured:

```bash
curl -i --resolve bank.company.com:443:GATEWAY_IP \
  https://bank.company.com/
```

Also test the application assets and API paths, not only the first HTML response.

### Step 9 — Troubleshoot if the route does not work

```bash
kubectl get pods -n envoy-gateway-system
kubectl logs -n envoy-gateway-system deployment/envoy-gateway
kubectl get gateway -A -o wide
kubectl get httproute -A
kubectl get svc -A
kubectl describe gateway fintech-gateway -n gateway-system
kubectl describe httproute banking-route -n banking
```

Common checks:

- Is the GatewayClass accepted by the intended controller?
- Is the Gateway programmed and does it have an address?
- Is the HTTPRoute accepted and attached to the expected listener?
- Does the listener allow the route's namespace?
- Does the backend Service exist, use the correct port and have ready endpoints?
- Is the external IP assigned and reachable?
- Do DNS, firewall, security group and TLS settings match the intended hostname?

## 5. Quick memory trick

Remember the Gateway API resource flow as:

**Class → Gateway → Route → Service → Pods**

- **GatewayClass:** Which controller?
- **Gateway:** Where and how does traffic enter?
- **HTTPRoute:** Which hostname/path goes where?
- **Service:** Which application backend?
- **Pods:** Where the application runs.

Remember the team ownership model:

- **Platform team:** installs CRDs/controller and manages GatewayClass and shared Gateway infrastructure.
- **Application team:** manages its HTTPRoutes and backend Services.
- **Security/platform governance:** controls which namespaces can attach routes, TLS policies and permitted traffic.

Remember the cost point:

**One shared external Load Balancer can serve multiple domains when the controller and architecture support it.** Hostname/path routing directs traffic to the correct Service. This can reduce duplicated Load Balancers, but capacity, security, high availability and failure-domain requirements must still be assessed.

## Official references for this revision section

- [Gateway API v1.0 GA announcement — 31 October 2023](https://kubernetes.io/blog/2023/10/31/gateway-api-ga/)
- [Envoy Gateway v1.6 Helm installation guide](https://gateway.envoyproxy.io/v1.6/install/install-helm/)
- [Envoy Gateway installation and compatibility documentation](https://gateway.envoyproxy.io/)
- [Gateway API concepts and resource model](https://gateway-api.sigs.k8s.io/concepts/api-overview/)
- [Envoy Gateway compatibility matrix](https://gateway.envoyproxy.io/news/releases/matrix/)

## Credits

**Developed and Implemented By:**  
**Sreekanth K**  
*Lead DevSecOps and Site Reliability Engineer*
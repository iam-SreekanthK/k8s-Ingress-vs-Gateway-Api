# Ingress path-based routing — one domain, multiple application namespaces

This scenario uses F5 NGINX Mergeable Ingress resources:
- A **master** Ingress owns the shared hostname and TLS configuration.
- **Minion** Ingress resources add path/backend rules from each application namespace.

Apply:

```bash
kubectl apply -f ingress/03-path-based/01-shared-domain-master-minions.yaml
kubectl get ingress -A
```

Test (replace the IP if using the dual-entrypoint Helm values):

```bash
curl -k -i --resolve www.test.fintech.com:443:192.168.56.240 https://www.test.fintech.com/aureonbank/
curl -k -i --resolve www.test.fintech.com:443:192.168.56.240 https://www.test.fintech.com/shopsphere/
curl -k -i --resolve www.test.fintech.com:443:192.168.56.240 https://www.test.fintech.com/payflow/
```

The frontend applications must be configured to serve assets and API requests under their respective prefixes (`/aureonbank`, `/shopsphere`, `/payflow`). An Ingress path match does not automatically strip or rewrite the prefix.

**Controller-specific note:** `nginx.org/mergeable-ingress-type: master|minion` is an F5 NGINX Ingress Controller feature. It is not part of the portable Kubernetes Ingress API. F5 documentation:
https://docs.f5.com/nginx-ingress-controller/configuration/ingress-resources/cross-namespace-configuration/

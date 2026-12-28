# Ingress validation and tests

Run from the extracted archive root.

## 1. Check controller and class

```bash
kubectl get pods -n nginx-ingress
kubectl get ingressclass
kubectl get svc -n nginx-ingress
```

Wait until the controller Service has an external IP. For the single-LB profile, it should be the configured MetalLB IP (default `192.168.56.240`).

## 2. Host-based scenario

Apply:

```bash
kubectl apply -f ingress/02-host-based/01-direct-hosts-ingress.yaml
kubectl get ingress -A
```

All three domains use the same Ingress Controller entry point, but each hostname has its own Ingress resource and backend mapping.

```bash
curl -k -i --resolve www.test.aureonbank.com:443:192.168.56.240 https://www.test.aureonbank.com/
curl -k -i --resolve www.test.shopsphere.com:443:192.168.56.240 https://www.test.shopsphere.com/
curl -k -i --resolve www.test.payflow.com:443:192.168.56.240 https://www.test.payflow.com/
```

Replace `192.168.56.240` with the actual external IP. The `-k` flag is only for the self-signed lab certificate.

## 3. Path-based scenario (F5 Mergeable Ingress)

Do not apply this scenario at the same time as the host-based scenario for overlapping hostnames unless you intentionally design the host ownership and IP mappings. The shared path scenario uses `www.test.fintech.com`.

```bash
kubectl apply -f ingress/03-path-based/01-shared-domain-master-minions.yaml
kubectl get ingress -A
```

Test:

```bash
curl -k -i --resolve www.test.fintech.com:443:192.168.56.240 https://www.test.fintech.com/aureonbank/
curl -k -i --resolve www.test.fintech.com:443:192.168.56.240 https://www.test.fintech.com/shopsphere/
curl -k -i --resolve www.test.fintech.com:443:192.168.56.240 https://www.test.fintech.com/payflow/
```

Replace the IP with the actual Ingress Controller address.

**Important:** The master/minion pattern and `nginx.org/mergeable-ingress-type` annotations are F5 NGINX Ingress Controller features, not portable Kubernetes Ingress API behaviour. The backend Services stay in their own application namespaces. See the F5 cross-namespace configuration documentation:
https://docs.f5.com/nginx-ingress-controller/configuration/ingress-resources/cross-namespace-configuration/

## 4. Troubleshooting

```bash
kubectl describe ingress -A
kubectl logs -n nginx-ingress deployment/<controller-deployment-name>
kubectl get endpoints -n banking
kubectl get endpoints -n shopping
kubectl get endpoints -n payments
```

Discover the actual controller Deployment name with:

```bash
kubectl get deployments -n nginx-ingress
```

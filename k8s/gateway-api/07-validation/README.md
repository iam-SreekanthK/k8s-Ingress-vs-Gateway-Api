# Gateway API validation

```bash
kubectl get gatewayclass
kubectl get gateway -A
kubectl get httproute -A
kubectl describe gateway fintech-gateway -n gateway-system
kubectl get svc -A
kubectl get pods -n envoy-gateway-system
```

Check status conditions:
- Gateway: `Accepted=True`, `Programmed=True`.
- HTTPRoute: `Accepted=True`, `ResolvedRefs=True`.

Get the Gateway address:

```bash
kubectl get gateway fintech-gateway -n gateway-system \
  -o jsonpath='{.status.addresses[0].value}'; echo
```

Check Envoy Gateway controller logs:

```bash
kubectl logs -n envoy-gateway-system deployment/envoy-gateway
```

Troubleshooting:
- Confirm the GatewayClass controller name is correct.
- Confirm `fintech-tls` exists in `gateway-system`.
- Confirm each route namespace has label `gateway-access=fintech`.
- Confirm each route references the correct Gateway namespace and listener `sectionName`.
- Confirm backend Service names/ports and endpoints exist.
- Confirm the MetalLB IP `192.168.56.242` is in the pool and not already allocated.
- Confirm firewall/network paths permit ports 80 and 443.

# Weighted traffic splitting (90/10)

This scenario routes approximately 90% of matching requests to `stable-echo` and 10% to `canary-echo`. The two backends are echo deployments in a dedicated `routing-demo` namespace so the test does not depend on the fintech application image versions.

Execution order:

```bash
kubectl apply -f gateway-api/04-weighted-traffic-split/01-demo-backends.yaml
kubectl rollout status deployment/stable-echo -n routing-demo
kubectl rollout status deployment/canary-echo -n routing-demo
kubectl apply -f gateway-api/04-weighted-traffic-split/02-weighted-httproute.yaml
kubectl get httproute weighted-traffic-split -n routing-demo
```

Test repeated requests:

```bash
for i in $(seq 1 30); do
  curl -sk --resolve www.test.fintech.com:443:192.168.56.242 \
    https://www.test.fintech.com/traffic-split
  echo
done
```

Inspect the response's namespace/pod fields to see which backend handled the request. A 90/10 weight is a traffic distribution target over many requests, not a guarantee that every block of ten requests contains exactly nine stable and one canary request. Long-lived connections, retries, load and sampling can affect observed counts.

To use real application versions, replace the echo Deployments/Services with separate stable and canary application Deployments and Services. Ensure the Services select only their respective version Pods.

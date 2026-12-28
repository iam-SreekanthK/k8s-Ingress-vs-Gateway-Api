# Header-based routing

Requests to `/header-demo` with `x-release: canary` go to `canary-echo`. Requests without that header go to `stable-echo`.

Prerequisite: apply `gateway-api/04-weighted-traffic-split/01-demo-backends.yaml` first (or provide equivalent Services).

```bash
kubectl apply -f gateway-api/05-header-based-routing/01-header-route.yaml
```

Test canary header:

```bash
curl -sk --resolve www.test.fintech.com:443:192.168.56.242 \
  -H 'x-release: canary' https://www.test.fintech.com/header-demo
```

Test default stable route:

```bash
curl -sk --resolve www.test.fintech.com:443:192.168.56.242 \
  https://www.test.fintech.com/header-demo
```

Inspect the response to identify the backend Pod.

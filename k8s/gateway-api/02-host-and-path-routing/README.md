# Gateway API host-based and path-based routing

## Scenario A — Host-based routing

One Gateway external IP accepts three different hostnames. Each hostname has its own HTTPS listener and HTTPRoute. Each route sends `/api` to the API Service and `/` to the UI Service.

Apply:

```bash
kubectl apply -f gateway-api/02-host-and-path-routing/00-host-based-httproutes.yaml
kubectl get httproute -A
```

Test (replace the IP if needed):

```bash
curl -k -i --resolve www.test.aureonbank.com:443:192.168.56.242 https://www.test.aureonbank.com/
curl -k -i --resolve www.test.shopsphere.com:443:192.168.56.242 https://www.test.shopsphere.com/
curl -k -i --resolve www.test.payflow.com:443:192.168.56.242 https://www.test.payflow.com/
```

## Scenario B — Path-based routing

One shared hostname, `www.test.fintech.com`, uses URL paths to select each application.

Apply:

```bash
kubectl apply -f gateway-api/02-host-and-path-routing/01-fintech-shared-paths.yaml
kubectl get httproute -A
```

Test:

```bash
curl -k -i --resolve www.test.fintech.com:443:192.168.56.242 https://www.test.fintech.com/aureonbank/
curl -k -i --resolve www.test.fintech.com:443:192.168.56.242 https://www.test.fintech.com/shopsphere/
curl -k -i --resolve www.test.fintech.com:443:192.168.56.242 https://www.test.fintech.com/payflow/
```

The frontends must support the selected path prefixes. The route forwards the path as-is unless a URLRewrite filter is configured.

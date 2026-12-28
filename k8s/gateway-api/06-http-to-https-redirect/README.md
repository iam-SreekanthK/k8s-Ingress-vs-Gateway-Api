# HTTP to HTTPS redirect

The Gateway has an HTTP listener on port 80 and an HTTPS listener on port 443. This HTTPRoute attaches to the HTTP listener and redirects requests to HTTPS.

```bash
kubectl apply -f gateway-api/06-http-to-https-redirect/01-redirect-httproute.yaml
kubectl get httproute fintech-http-to-https -n banking
```

Test:

```bash
curl -i --resolve www.test.fintech.com:80:192.168.56.242 \
  http://www.test.fintech.com/
```

Expected: HTTP `301` redirect with an HTTPS `Location` header. This is a lab example; ensure the HTTPS listener and certificate are working before enabling the redirect.

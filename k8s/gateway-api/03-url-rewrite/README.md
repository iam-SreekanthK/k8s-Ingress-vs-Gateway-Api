# URL rewrite scenario

Purpose: accept `/banking-rewrite/...` at the Gateway and replace that prefix with `/` before forwarding to `banking-ui`.

Example:
- Client request: `https://www.test.fintech.com/banking-rewrite/`
- Upstream request path: `/`

Apply:

```bash
kubectl apply -f gateway-api/03-url-rewrite/01-banking-url-rewrite.yaml
kubectl get httproute banking-url-rewrite -n banking -o yaml
```

Test:

```bash
curl -k -i --resolve www.test.fintech.com:443:192.168.56.242 \
  https://www.test.fintech.com/banking-rewrite/
```

The backend must be able to serve the rewritten path. If the frontend depends on a fixed prefix for assets or API URLs, adjust the frontend configuration or choose a rewrite target that it supports.

This uses the standard `HTTPRoute` `URLRewrite` filter with `ReplacePrefixMatch`. Controller support/conformance must be checked for the installed release.

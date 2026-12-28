# Gateway API execution track

Follow the exact order and scenario descriptions in the root `README.md`.

Execution folders:
- `00-install/`: Envoy Gateway + Gateway API CRDs.
- `01-base-gateway/`: platform-owned GatewayClass and Gateway with HTTPS host listeners and an HTTP redirect listener.
- `02-host-and-path-routing/00-host-based-httproutes.yaml`: three separate application domains on one Gateway IP.
- `02-host-and-path-routing/01-fintech-shared-paths.yaml`: one shared Fintech hostname with app-specific paths.
- `03-url-rewrite/`: standard HTTPRoute URLRewrite filter.
- `04-weighted-traffic-split/`: 90/10 stable/canary weighted backend references.
- `05-header-based-routing/`: route to canary based on request header.
- `06-http-to-https-redirect/`: redirect HTTP listener traffic to HTTPS.
- `07-validation/`: status checks and troubleshooting.

Gateway API features are standardised at the API level, but controller support and conformance still matter. Check the Envoy Gateway compatibility matrix and feature documentation for the exact installed release.

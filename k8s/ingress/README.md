# Ingress execution track

Follow the exact order and scenario descriptions in the root `README.md`.

- `00-install/`: F5 NGINX Ingress Controller Helm installation and single/dual LoadBalancer values.
- `01-tls/`: creates local self-signed TLS Secrets.
- `02-host-based/`: separate application domains and backend Services.
- `03-path-based/`: one shared domain with app-specific paths using F5 NGINX Mergeable Ingress master/minion resources.
- `04-validation/`: curl tests and troubleshooting.

**Important:** The path-based master/minion manifests use F5 NGINX-specific annotations. They are not portable to arbitrary Ingress controllers.

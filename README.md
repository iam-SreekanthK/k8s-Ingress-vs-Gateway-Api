# Fintech Lab — Banking, Shopping and Payments

A local Docker Compose and Kubernetes learning lab with three independent demo applications:

- **AureonBank:** React frontend, FastAPI backend, PostgreSQL.
- **ShopSphere:** React frontend, Go backend, MongoDB (root authentication enabled for the lab).
- **PayFlow:** React frontend, Java backend, MySQL.

This is a demonstration environment only. It does not connect to a real bank, card network, UPI rail or payment gateway. Never enter real banking credentials, PINs or OTPs. Kubernetes Secret values in the sample manifests are lab placeholders; replace them before deployment and do not treat base64-encoded Kubernetes Secrets as encryption.

## Repository layout

```text
banking/                 AureonBank source
shopping/                ShopSphere source
payments/                PayFlow source
certs/                   Empty output directory; generate local mkcert files here
k8s/gateway-api/        Envoy Gateway API manifests
k8s/                     Numbered Kubernetes manifests and Helm values
docker-compose.yml       Local Docker Compose deployment
.env                     Local Compose configuration (ignored by Git)
.env.example             Safe configuration template
K8S-EXECUTION-ORDER.md   Full Kubernetes deployment, TLS, validation and uninstall guide
DEMO-USERS-AND-PAYMENTS.md
TROUBLESHOOTING.md
```

## Start with the documentation

1. Read this file and `TROUBLESHOOTING.md`.
2. For Kubernetes, follow [`K8S-EXECUTION-ORDER.md`](K8S-EXECUTION-ORDER.md) from top to bottom. It has two alternative north-south routing paths: F5 NGINX Ingress or Envoy Gateway API.
3. For the exact manifest index, see [`k8s/README.md`](k8s/README.md).

The numbered manifests are not all interchangeable. Helm values are not Kubernetes manifests. Do not apply both routing options to the same hostname/IP mapping.

## Docker Compose

From the repository root, with Docker Desktop or Docker Engine running. Create your local environment file first and replace the sample values:

```bash
cp .env.example .env
# Edit .env; use an alphanumeric MongoDB password or URL-encode URI-reserved characters.
docker compose config
docker compose build
docker compose up -d
docker compose ps
```

Stop without deleting database volumes:

```bash
docker compose down
```

**Destructive reset:** `docker compose down -v` deletes database volumes and all data in them. Use only when you intentionally want fresh demo databases.

## Kubernetes application images

The current image references in `k8s/04-applications.yaml` are:

```text
sreekanth966/aureon-bank-api:v1
sreekanth966/aureon-bank-web:v1
sreekanth966/shopsphere-api:v1
sreekanth966/shopsphere-web:v1
sreekanth966/payflow-api:v1
sreekanth966/payflow-web:v1
```

Build and push the six images manually from the repository root (authenticate with `docker login` first):

```bash
docker build -t sreekanth966/aureon-bank-api:v1 banking/backend && docker push sreekanth966/aureon-bank-api:v1
docker build -t sreekanth966/aureon-bank-web:v1 banking/frontend && docker push sreekanth966/aureon-bank-web:v1
docker build -t sreekanth966/shopsphere-api:v1 shopping/backend && docker push sreekanth966/shopsphere-api:v1
docker build -t sreekanth966/shopsphere-web:v1 shopping/frontend && docker push sreekanth966/shopsphere-web:v1
docker build -t sreekanth966/payflow-api:v1 payments/backend && docker push sreekanth966/payflow-api:v1
docker build -t sreekanth966/payflow-web:v1 payments/frontend && docker push sreekanth966/payflow-web:v1
```

If you use a different registry, update all six `image:` references before applying the application manifest.

## Security and data warnings

- `.env` contains local demo credentials and is ignored by Git. Never commit it; use `.env.example` as a template and replace the values.
- TLS certificates and private keys are intentionally excluded. Generate your own local certificate using Step 05 in the Kubernetes guide. mkcert certificates are for local development only.
- Never share the mkcert CA private key (`rootCA-key.pem`). Keep generated certificate private keys out of source control.
- Kubernetes demo Secrets are not a production secrets-management solution.
- local-path PVCs use node-local storage and are not highly available. Read the uninstall section before deleting PVCs or namespaces.

---

## Credits

**Developed and Implemented By:**  
**Sreekanth K**  
*Lead DevSecOps and Site Reliability Engineer*


## ShopSphere delivery addresses

ShopSphere now supports a saved delivery-address book. After signing in, open **Delivery Addresses** in the left sidebar to add multiple Home/Work/Other addresses, set a default, or delete an address. During checkout, choose a saved address from the dropdown. If the customer has no saved address, checkout provides a shortcut to add one. Orders retain an address snapshot so later changes or deletion of an address do not rewrite past order delivery details.

Address records are embedded in MongoDB `shoppingdb.customers.addresses`; no database migration or new collection is needed. See `shopping/README.md` for the address API contract and validation details.

For a completely fresh local lab database, `docker compose down -v` followed by `docker compose up -d --build` recreates all database volumes. **Warning:** `down -v` deletes all persisted lab data across Banking, ShopSphere and PayFlow. It is not required as a migration step for the address-book feature.

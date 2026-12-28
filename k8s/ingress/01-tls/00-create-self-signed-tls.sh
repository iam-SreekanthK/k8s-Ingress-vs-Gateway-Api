#!/usr/bin/env bash
set -euo pipefail

# LOCAL LAB ONLY. Use organisation PKI/cert-manager/approved certificate automation in production.
# Run from the extracted archive root. Requires openssl and kubectl.
mkdir -p .local-certs

cat > .local-certs/fintech-san.cnf <<'EOF'
[req]
default_bits = 2048
prompt = no
default_md = sha256
distinguished_name = dn
x509_extensions = v3_req
[dn]
CN = www.test.fintech.com
[v3_req]
subjectAltName = @alt_names
[alt_names]
DNS.1 = www.test.fintech.com
DNS.2 = www.test.aureonbank.com
DNS.3 = www.test.shopsphere.com
DNS.4 = www.test.payflow.com
EOF

openssl req -x509 -nodes -days 365 -newkey rsa:2048 \
  -keyout .local-certs/fintech.key \
  -out .local-certs/fintech.crt \
  -config .local-certs/fintech-san.cnf

kubectl create secret tls aureonbank-tls -n banking \
  --cert=.local-certs/fintech.crt --key=.local-certs/fintech.key \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret tls shopsphere-tls -n shopping \
  --cert=.local-certs/fintech.crt --key=.local-certs/fintech.key \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret tls payflow-tls -n payments \
  --cert=.local-certs/fintech.crt --key=.local-certs/fintech.key \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret tls fintech-tls -n gateway-system \
  --cert=.local-certs/fintech.crt --key=.local-certs/fintech.key \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Created self-signed lab certificates. Browsers will show a trust warning until this CA/certificate is trusted."

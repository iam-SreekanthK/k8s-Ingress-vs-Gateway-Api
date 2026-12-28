#!/usr/bin/env bash
set -euo pipefail

# F5 NGINX Ingress Controller Helm chart.
# Use the single-LB values file for one shared IP across all application domains.
# Use the dual-entrypoint values file only when you intentionally want separate IPs
# for the direct-host and shared-path demonstrations.

CHART_VERSION="${CHART_VERSION:-2.9.2}"
VALUES_FILE="${VALUES_FILE:-ingress/00-install/02-f5-nginx-values-single-lb.yaml}"

helm repo add nginx-stable https://helm.nginx.com/stable
helm repo update

helm upgrade --install nginx-ingress nginx-stable/nginx-ingress \
  --version "${CHART_VERSION}" \
  --namespace nginx-ingress \
  --create-namespace \
  --values "${VALUES_FILE}"

kubectl wait --for=condition=Available --timeout=5m deployment --all -n nginx-ingress
kubectl get ingressclass
kubectl get svc -n nginx-ingress

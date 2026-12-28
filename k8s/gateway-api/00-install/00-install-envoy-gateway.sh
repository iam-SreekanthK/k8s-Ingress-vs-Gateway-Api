#!/usr/bin/env bash
set -euo pipefail

# IMPORTANT:
# This lab was originally built around Kubernetes v1.32.x.
# Envoy Gateway v1.8.x supports Kubernetes v1.32 but is EOL as of 2026-11-08.
# Use this legacy version ONLY in an isolated learning lab on Kubernetes v1.32.
# For maintained releases, upgrade Kubernetes to v1.34+ and use Envoy Gateway v1.10.x
# after checking the current official compatibility matrix.

K8S_MINOR="$(kubectl version -o jsonpath='{.serverVersion.minor}' | sed 's/+//')"
EG_VERSION="${ENVOY_GATEWAY_VERSION:-}"

if [[ -z "${EG_VERSION}" ]]; then
  if [[ "${K8S_MINOR}" == "32" ]]; then
    EG_VERSION="v1.8.6"
    echo "WARNING: Envoy Gateway ${EG_VERSION} is EOL. Lab-only on Kubernetes 1.32."
  elif [[ "${K8S_MINOR}" == "34" || "${K8S_MINOR}" == "35" || "${K8S_MINOR}" == "36" || "${K8S_MINOR}" == "37" ]]; then
    EG_VERSION="v1.10.1"
  else
    echo "No default version selected for Kubernetes minor ${K8S_MINOR}."
    echo "Check https://gateway.envoyproxy.io/news/releases/matrix/ and set ENVOY_GATEWAY_VERSION."
    exit 1
  fi
fi

echo "Installing Envoy Gateway ${EG_VERSION} for Kubernetes minor ${K8S_MINOR}"
helm upgrade --install eg oci://docker.io/envoyproxy/gateway-helm \
  --version "${EG_VERSION}" \
  --namespace envoy-gateway-system \
  --create-namespace

kubectl wait --timeout=5m -n envoy-gateway-system \
  deployment/envoy-gateway --for=condition=Available

kubectl get pods -n envoy-gateway-system
kubectl get crds | grep gateway

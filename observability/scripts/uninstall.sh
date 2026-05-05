#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
CLUSTER_NAME=${CLUSTER_NAME:-obs}
DELETE_CRDS=${DELETE_CRDS:-false}

if command -v helm >/dev/null 2>&1; then
  echo "[INFO] Uninstalling Helm releases"
  helm uninstall kps -n monitoring >/dev/null 2>&1 || true
  helm uninstall ingress-nginx -n ingress-nginx >/dev/null 2>&1 || true
fi

if command -v kubectl >/dev/null 2>&1; then
  echo "[INFO] Deleting namespaces"
  kubectl delete namespace demo monitoring ingress-nginx --ignore-not-found=true

  if [[ "$DELETE_CRDS" == "true" ]]; then
    echo "[INFO] Deleting monitoring CRDs"
    kubectl delete crd alertmanagerconfigs.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd alertmanagers.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd podmonitors.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd probes.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd prometheusagents.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd prometheuses.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd prometheusrules.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd scrapeconfigs.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd servicemonitors.monitoring.coreos.com --ignore-not-found=true
    kubectl delete crd thanosrulers.monitoring.coreos.com --ignore-not-found=true
  fi
fi

if command -v kind >/dev/null 2>&1; then
  echo "[INFO] Deleting kind cluster: $CLUSTER_NAME"
  kind delete cluster --name "$CLUSTER_NAME"
fi

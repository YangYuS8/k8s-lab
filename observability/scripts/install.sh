#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
CLUSTER_NAME=${CLUSTER_NAME:-obs}
KIND_CONFIG=${KIND_CONFIG:-"$ROOT_DIR/clusters/kind/$CLUSTER_NAME/kind-observability.yaml"}
INGRESS_VALUES=${INGRESS_VALUES:-"$ROOT_DIR/helm/ingress-nginx/values.yaml"}
KPS_VALUES=${KPS_VALUES:-"$ROOT_DIR/helm/kube-prometheus-stack/values.yaml"}

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "[ERROR] Missing command: $1" >&2
    exit 1
  }
}

for cmd in kind kubectl helm; do
  require_cmd "$cmd"
done

if ! kind get clusters | grep -qx "$CLUSTER_NAME"; then
  echo "[INFO] Creating kind cluster: $CLUSTER_NAME"
  kind create cluster --name "$CLUSTER_NAME" --config "$KIND_CONFIG"
else
  echo "[INFO] kind cluster already exists: $CLUSTER_NAME"
fi

echo "[INFO] Cluster nodes"
kubectl get nodes -o wide

echo "[INFO] Installing ingress-nginx"
helm repo add ingress-nginx https://kubernetes.github.io/ingress-nginx >/dev/null 2>&1 || true
helm repo update
helm upgrade --install ingress-nginx ingress-nginx/ingress-nginx \
  -n ingress-nginx \
  --create-namespace \
  -f "$INGRESS_VALUES" \
  --wait

echo "[INFO] Installing kube-prometheus-stack"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
helm upgrade --install kps prometheus-community/kube-prometheus-stack \
  -n monitoring \
  -f "$KPS_VALUES" \
  --wait \
  --timeout 10m

echo "[INFO] Applying demo manifests"
kubectl apply -f "$ROOT_DIR/manifests/demo/namespace.yaml"
kubectl apply -f "$ROOT_DIR/manifests/demo/prometheus-example-app.yaml"
kubectl apply -f "$ROOT_DIR/manifests/demo/servicemonitor.yaml"

echo "[INFO] Current ingress resources"
kubectl get ingress -A

echo "[INFO] Current ServiceMonitors"
kubectl get servicemonitors -A

echo "[INFO] Access endpoints after adding /etc/hosts entries"
echo "  http://grafana.local:8080"
echo "  http://prometheus.local:8080"
echo "  http://alertmanager.local:8080"
echo "[INFO] Default Grafana login: admin / admin"

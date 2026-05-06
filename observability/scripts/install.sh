#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
CLUSTER_NAME=${CLUSTER_NAME:-obs}
KIND_CONFIG=${KIND_CONFIG:-"$ROOT_DIR/clusters/kind/$CLUSTER_NAME/kind-observability.yaml"}
INGRESS_VALUES=${INGRESS_VALUES:-"$ROOT_DIR/helm/ingress-nginx/values.yaml"}
KPS_VALUES=${KPS_VALUES:-"$ROOT_DIR/helm/kube-prometheus-stack/values.yaml"}
DEFAULT_NO_PROXY='127.0.0.1,localhost,::1,10.0.0.0/8,172.16.0.0/12,192.168.0.0/16,.local,10.96.0.0/16,10.244.0.0/16,.svc,.svc.cluster,.svc.cluster.local'

require_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "[ERROR] Missing command: $1" >&2
    exit 1
  }
}

for cmd in kind kubectl helm docker; do
  require_cmd "$cmd"
done

configure_kind_node_proxy() {
  local gateway=""

  if [[ -n "${KIND_NODE_PROXY:-}" ]]; then
    gateway="$KIND_NODE_PROXY"
  elif [[ -n "${HTTP_PROXY:-${http_proxy:-}}" ]]; then
    local host_port proxy_url proxy_host
    proxy_url=${HTTP_PROXY:-${http_proxy}}
    host_port=${proxy_url#*://}
    proxy_host=${host_port%%:*}

    if [[ "$proxy_host" == "127.0.0.1" || "$proxy_host" == "localhost" ]]; then
      gateway=$(docker network inspect kind --format '{{range .IPAM.Config}}{{println .Gateway}}{{end}}' 2>/dev/null | grep -E '^[0-9]+\.' | head -n1 || true)
      if [[ -z "$gateway" || "$gateway" == "<no value>" ]]; then
        gateway=$(docker exec "${CLUSTER_NAME}-control-plane" sh -lc "ip route | awk '/default/ {print \$3; exit}'")
      fi
      if [[ -z "$gateway" ]]; then
        echo "[ERROR] Failed to detect kind node gateway for local proxy" >&2
        exit 1
      fi
      KIND_NODE_PROXY="http://${gateway}:${host_port##*:}"
      echo "[INFO] Detected local host proxy ${proxy_url}; rewriting kind node containerd proxy to ${KIND_NODE_PROXY}"
    else
      KIND_NODE_PROXY="$proxy_url"
    fi
  else
    echo "[INFO] HTTP_PROXY not set; skipping kind node proxy injection"
    return
  fi

  local no_proxy_value="${NO_PROXY:-${no_proxy:-$DEFAULT_NO_PROXY}}"
  for node in $(kind get nodes --name "$CLUSTER_NAME"); do
    echo "[INFO] Configuring containerd proxy on $node"
    docker exec "$node" sh -lc 'mkdir -p /etc/systemd/system/containerd.service.d'
    cat <<EOF | docker exec -i "$node" sh -lc 'cat > /etc/systemd/system/containerd.service.d/10-proxy.conf'
[Service]
Environment="HTTP_PROXY=${KIND_NODE_PROXY}"
Environment="HTTPS_PROXY=${KIND_NODE_PROXY}"
Environment="NO_PROXY=${no_proxy_value}"
EOF
    docker exec "$node" systemctl daemon-reload
    docker exec "$node" systemctl restart containerd
  done
}

if ! kind get clusters | grep -qx "$CLUSTER_NAME"; then
  echo "[INFO] Creating kind cluster: $CLUSTER_NAME"
  kind create cluster --name "$CLUSTER_NAME" --config "$KIND_CONFIG"
else
  echo "[INFO] kind cluster already exists: $CLUSTER_NAME"
fi

echo "[INFO] Cluster nodes"
kubectl get nodes -o wide

configure_kind_node_proxy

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

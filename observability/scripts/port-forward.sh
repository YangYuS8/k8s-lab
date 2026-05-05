#!/usr/bin/env bash
set -euo pipefail

TARGET=${1:-grafana}
NAMESPACE=monitoring

case "$TARGET" in
  grafana)
    SERVICE="kps-grafana"
    LOCAL_PORT=${LOCAL_PORT:-3000}
    REMOTE_PORT=80
    ;;
  prometheus)
    SERVICE="kps-kube-prometheus-stack-prometheus"
    LOCAL_PORT=${LOCAL_PORT:-9090}
    REMOTE_PORT=9090
    ;;
  alertmanager)
    SERVICE="kps-kube-prometheus-stack-alertmanager"
    LOCAL_PORT=${LOCAL_PORT:-9093}
    REMOTE_PORT=9093
    ;;
  *)
    echo "Usage: $0 [grafana|prometheus|alertmanager]" >&2
    exit 1
    ;;
esac

echo "[INFO] Port-forwarding svc/$SERVICE in namespace $NAMESPACE"
echo "[INFO] Open http://127.0.0.1:$LOCAL_PORT"
kubectl -n "$NAMESPACE" port-forward "svc/$SERVICE" "$LOCAL_PORT:$REMOTE_PORT"

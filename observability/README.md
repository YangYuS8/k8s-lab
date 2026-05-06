# observability

这是 `k8s-lab` 仓库中的一个可观测性实验目录，用来在 `kind` 中部署一套最小但完整的可观测性练习环境。

如果你是从仓库根目录进入这里，建议先看：

- [`../README.md`](../README.md)

那里负责整个实验仓库的总览，这个 README 只负责当前 `observability/` 目录的详细说明。

当前方案包含：

- `kind` 多节点集群
- `ingress-nginx`
- `kube-prometheus-stack`
- `Grafana / Prometheus / Alertmanager` 的 Ingress 访问
- `ServiceMonitor` 接入一个示例应用

## 目录结构

```text
observability/
├── clusters/
│   └── kind/
│       └── obs/
│           └── kind-observability.yaml
├── helm/
│   ├── ingress-nginx/
│   │   └── values.yaml
│   └── kube-prometheus-stack/
│       └── values.yaml
├── manifests/
│   └── demo/
│       ├── namespace.yaml
│       ├── prometheus-example-app.yaml
│       └── servicemonitor.yaml
├── scripts/
│   ├── install.sh
│   ├── uninstall.sh
│   └── port-forward.sh
└── README.md
```

## 每个目录放什么

### `clusters/kind/obs/`
放 kind 集群配置。

这里的 `kind-observability.yaml` 负责：

- 创建 1 个 control-plane + 2 个 worker
- 把宿主机 `8080/8443` 映射到 kind 节点里的 `30080/30443`
- 为 Ingress 访问做准备

### `helm/ingress-nginx/`
放 `ingress-nginx` 的 Helm values。

这里把 controller Service 固定成：

- HTTP: `30080`
- HTTPS: `30443`

这样才能和 kind 的端口映射对上。

### `helm/kube-prometheus-stack/`
放 `kube-prometheus-stack` 的 Helm values。

这里主要做了几件事：

- 打开 Grafana / Prometheus / Alertmanager 的 Ingress
- 设置 Prometheus 的采集频率和保留时间
- 允许发现跨命名空间的 `ServiceMonitor / PodMonitor / PrometheusRule`
- 限制本地实验环境里的资源占用
- 关闭 kind 里常见但容易报 `Down` 的控制平面监控项

### `manifests/demo/`
放示例应用资源。

拆成 3 个文件：

- `namespace.yaml`：创建 `demo` 命名空间
- `prometheus-example-app.yaml`：创建 Deployment + Service
- `servicemonitor.yaml`：声明 Prometheus 应该如何发现并抓取这个应用

### `scripts/`
放执行脚本。

- `install.sh`：一键创建 kind、安装 ingress-nginx、安装 kube-prometheus-stack、应用 demo manifests
- `uninstall.sh`：卸载监控栈并删除 kind 集群
- `port-forward.sh`：不走 Ingress 时，临时本地转发 Grafana / Prometheus / Alertmanager

## 依赖要求

运行前请确认本机已有：

- `kind`
- `kubectl`
- `helm`
- Docker 或其他 kind 可用的容器环境

简单检查：

```bash
kind version
kubectl version --client
helm version
```

## 快速开始

### 1. 安装整套环境

```bash
chmod +x scripts/*.sh
./scripts/install.sh
```

如果你的宿主机代理是本地回环地址，比如：

- `HTTP_PROXY=http://127.0.0.1:7890`
- `HTTPS_PROXY=http://127.0.0.1:7890`

也可以直接执行上面的脚本。`install.sh` 会自动把 kind 节点里的 `containerd` 代理改写成 Docker `kind` 网络里的宿主机网关地址，避免节点内部继续访问它自己的 `127.0.0.1:7890`。

如果你想手工指定 kind 节点该使用哪个代理，也可以这样执行：

```bash
KIND_NODE_PROXY=http://172.18.0.1:7890 ./scripts/install.sh
```

这里的 `172.18.0.1` 只是当前默认 Docker bridge/kind 网络里常见的宿主机网关地址，实际环境如果不同，请改成你机器上的真实网关地址。

### 2. 配置本地域名

```bash
echo "127.0.0.1 grafana.local prometheus.local alertmanager.local" | sudo tee -a /etc/hosts
```

### 3. 浏览器访问

- `http://grafana.local:8080`
- `http://prometheus.local:8080`
- `http://alertmanager.local:8080`

Grafana 默认账号密码：

```text
admin
admin
```

## 验证环境

### 看 Pod 是否正常

```bash
kubectl get pods -n ingress-nginx
kubectl get pods -n monitoring
kubectl get pods -n demo
```

### 看 Ingress 是否创建成功

```bash
kubectl get ingress -A
```

### 看 ServiceMonitor 是否存在

```bash
kubectl get servicemonitors -A
kubectl describe servicemonitor -n demo prometheus-example-app
```

### 去 Prometheus 看 Targets

打开：

- `http://prometheus.local:8080`

然后查看：

- `Status -> Targets`

如果正常，应该能看到 `demo/prometheus-example-app` 相关 target。

## 使用 port-forward

如果你不想改 `/etc/hosts`，也可以临时转发：

```bash
./scripts/port-forward.sh grafana
./scripts/port-forward.sh prometheus
./scripts/port-forward.sh alertmanager
```

默认端口：

- Grafana: `http://127.0.0.1:3000`
- Prometheus: `http://127.0.0.1:9090`
- Alertmanager: `http://127.0.0.1:9093`

## 清理环境

```bash
./scripts/uninstall.sh
```

如果还想顺便删除 Prometheus Operator 相关 CRD：

```bash
DELETE_CRDS=true ./scripts/uninstall.sh
```

## 后续可以继续练什么

这套环境搭好以后，比较值得继续练这些：

- 调整 `ServiceMonitor` 的发现范围
- 增加 `PodMonitor`
- 写一条 `PrometheusRule`
- 给 Alertmanager 配真实告警接收方式
- 观察某个应用从暴露 `/metrics` 到进入 Dashboard 的完整链路

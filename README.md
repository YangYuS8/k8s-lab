# k8s-lab

这是我的 Kubernetes 实验仓库，用来集中记录不同方向的本地练习、部署实验和排查记录。

仓库根目录主要承担两个作用：

- 作为整个仓库的说明入口
- 作为各个实验目录的索引

具体的安装步骤、配置说明和验证方法，会写在每个实验目录自己的 `README.md` 里。

## 当前实验目录

### `observability/`
本地 Kubernetes 可观测性实验。

内容包括：

- `kind` 多节点集群
- `ingress-nginx`
- `kube-prometheus-stack`
- `Grafana / Prometheus / Alertmanager`
- `ServiceMonitor` 示例接入

详细说明见：

- [`observability/README.md`](./observability/README.md)

## 目录约定

后续如果继续往这个仓库里加实验，推荐保持下面这种结构：

```text
k8s-lab/
├── README.md
├── observability/
│   ├── README.md
│   ├── clusters/
│   ├── helm/
│   ├── manifests/
│   └── scripts/
└── <next-lab>/
    ├── README.md
    └── ...
```

也就是说：

- 仓库根目录的 `README.md` 负责总览
- 每个实验子目录的 `README.md` 负责细节

## 之后可以继续加入什么

例如：

- 日志实验
- Ingress / Gateway API 实验
- 存储实验
- CNI / 网络实验
- Argo CD / GitOps 实验
- Operator / CRD 实验

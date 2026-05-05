# EKS Kubernetes Lab — EKS Cluster + Managed Node Groups + HPA + ALB Ingress

Provisions a production-style EKS cluster on AWS using Terraform, then deploys a containerized application using raw Kubernetes manifests. Demonstrates core K8s workload primitives: Deployment, Service, HPA, Ingress, and PodDisruptionBudget.

## Architecture

```
Internet
    │ HTTP :80
    ▼
[AWS ALB] ← created by ALB Ingress Controller from Ingress manifest
    │ (internet-facing, public subnets)
    ▼
[Kubernetes Service — ClusterIP]
    │
    ▼
[Deployment — 2-10 Pods via HPA]
    flask-app containers in private subnets
    ├── Pod A (us-east-1a)  CPU/memory limits enforced
    └── Pod B (us-east-1b)  topology spread — 1 pod per AZ minimum

[EKS Control Plane] — managed by AWS
    ├── API server, etcd, scheduler, controller manager
    └── Logs → CloudWatch /aws/eks/.../cluster

[Managed Node Group] — EC2 t3.medium in private subnets
    ├── OIDC provider → IAM Roles for Service Accounts (IRSA)
    └── SSM access — no SSH port required
```

## K8s Manifests

| File | Resource | Purpose |
|---|---|---|
| `namespace.yaml` | Namespace | Isolates app workloads |
| `deployment.yaml` | Deployment | RollingUpdate, non-root, resource limits, topology spread |
| `service.yaml` | Service (ClusterIP) | Internal load balancing |
| `ingress.yaml` | Ingress | ALB Ingress Controller creates external ALB |
| `hpa.yaml` | HorizontalPodAutoscaler | CPU 50% + memory 70% triggers, 2–10 pods |
| `pdb.yaml` | PodDisruptionBudget | minAvailable=1 during node drains/upgrades |

## What This Demonstrates

- **EKS managed cluster** — AWS-managed control plane, automated upgrades, HA etcd
- **Managed Node Groups** — EC2 nodes in private subnets with auto-repair and auto-scaling integration
- **OIDC + IRSA** — pods assume IAM roles without node-level credentials (zero static keys)
- **HPA (Horizontal Pod Autoscaler)** — scales 2→10 pods on CPU/memory; asymmetric stabilization windows prevent flapping
- **Topology spread constraints** — forces pods across AZs for multi-AZ HA without extra tooling
- **PodDisruptionBudget** — ensures at least 1 pod stays up during voluntary disruptions (node upgrades)
- **ALB Ingress Controller** — annotation-driven ALB provisioning; target-type=ip for direct pod routing
- **Control plane logging** — all 5 EKS log types shipped to CloudWatch for audit/debugging
- **Security** — non-root containers, read-only root filesystem, all Linux capabilities dropped

## Technologies

![Kubernetes](https://img.shields.io/badge/Kubernetes-326CE5?style=flat&logo=kubernetes&logoColor=white)
![AWS EKS](https://img.shields.io/badge/EKS-FF9900?style=flat&logo=amazon-aws&logoColor=white)
![Terraform](https://img.shields.io/badge/Terraform-7B42BC?style=flat&logo=terraform&logoColor=white)
![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat&logo=python&logoColor=white)

## Prerequisites

- Terraform >= 1.5.0
- AWS CLI configured
- `kubectl` installed
- `helm` installed (for ALB Ingress Controller)

## Deploy

### Step 1 — Provision EKS with Terraform
```bash
cd terraform/
terraform init
terraform apply
```

### Step 2 — Configure kubectl
```bash
# Output from Terraform
terraform output kubectl_config_command | bash
# Verify
kubectl get nodes
```

### Step 3 — Install ALB Load Balancer Controller (via Helm)
```bash
helm repo add eks https://aws.github.io/eks-charts
helm repo update
helm install aws-load-balancer-controller eks/aws-load-balancer-controller \
  -n kube-system \
  --set clusterName=<cluster-name> \
  --set serviceAccount.create=true \
  --set region=us-east-1 \
  --set vpcId=<vpc-id>
```

### Step 4 — Deploy the application
```bash
kubectl apply -f k8s/namespace.yaml
kubectl apply -f k8s/deployment.yaml
kubectl apply -f k8s/service.yaml
kubectl apply -f k8s/ingress.yaml
kubectl apply -f k8s/hpa.yaml
kubectl apply -f k8s/pdb.yaml
```

### Step 5 — Get the ALB URL
```bash
kubectl get ingress -n app flask-app
# Copy ADDRESS field — this is your public endpoint
```

### Test HPA scaling
```bash
# Install metrics-server first
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml

# Generate load to trigger scale-out
kubectl run -i --tty load-generator --rm --image=busybox --restart=Never -- \
  /bin/sh -c "while sleep 0.01; do wget -q -O- http://flask-app.app.svc.cluster.local/; done"

# Watch HPA react
kubectl get hpa -n app -w
```

## Tear Down
```bash
kubectl delete -f k8s/
cd terraform && terraform destroy
```

## File Structure

```
eks-kubernetes-lab/
├── terraform/
│   ├── providers.tf    # AWS + Kubernetes providers, OIDC auth
│   ├── variables.tf
│   ├── main.tf         # VPC, IAM roles, EKS cluster, managed node group, OIDC
│   └── outputs.tf      # cluster endpoint, kubectl command, OIDC ARN
└── k8s/
    ├── namespace.yaml
    ├── deployment.yaml  # RollingUpdate, resource limits, non-root, topology spread
    ├── service.yaml
    ├── ingress.yaml     # ALB Ingress Controller annotations
    ├── hpa.yaml         # CPU 50% + memory 70%, 2-10 replicas
    └── pdb.yaml         # minAvailable=1 during node drains
```

# Example Repo All

This folder is a self-contained reference repository for the FinAIOps app. It includes multiple IaC deployments and targets (Compose, Kubernetes, and AWS via Terraform), and an example CI pipeline that also does deployments.
As currently AI is also an integral part of any service or stack, we also include AI deployment patterns (mainly inference service models - LLMs, vision systems, whisper, etc - but, eventually, also agentic support systems such as RAG, MCP servers and A2A gateways)

TODO: Check the AI deployment
TODO: check<!-- and lightweight Rust services you can use as placeholders for cost and scaling experiments. -->

## Overview

- `compose-stack/docker-compose.yml` defines a multi-service stack (`web`, `api`, `worker`, `postgres`, `redis`) with CPU and memory limits/reservations.
- `kubernetes/` provides a second deployment target with namespace, services, deployments, requests/limits, and HPAs.
- `terraform/` contains conditional AWS infrastructure paths:
  - Creates ECS resources per service when `var.deployment_target = "ecs"`.
  - Creates EC2 launch templates and autoscaling groups per service when `var.deployment_target = "ec2"`.
  - Applies FinOps/FOCUS-friendly tags to support downstream allocation and reporting.
- `.gitlab-ci.yml` includes a simple pipeline with validation and deploy jobs for Kubernetes and Terraform (ECS path) so teams can extend jobs and add environment-specific tasks.
- `services/` includes minimal Rust workloads (`api`, `worker`) used by Compose and suitable as a base for app-specific logic and load patterns.

## Repository Layout

```text
examples/example-repo-all/
├── .gitlab-ci.yml
├── README.md
├── compose-stack/
│   ├── docker-compose.yml
│   └── hpa-example.yaml
├── kubernetes/
│   ├── api.yaml
│   ├── data-services.yaml
│   ├── hpa.yaml
│   ├── kustomization.yaml
│   ├── namespace.yaml
│   ├── web.yaml
│   └── worker.yaml
├── services/
│   ├── api/
│   │   ├── Cargo.toml
│   │   ├── Dockerfile
│   │   └── src/main.rs
│   └── worker/
│       ├── Cargo.toml
│       ├── Dockerfile
│       └── src/main.rs
└── terraform/
    ├── main.tf
    ├── outputs.tf
    ├── providers.tf
    ├── terraform.tfvars.example
    ├── templates/ec2-user-data.sh.tftpl
    └── variables.tf
```

## Deployment Targets

### 1) Compose Stack

Use this for local testing of service topology and declared resource envelopes.

```bash
cd compose-stack
docker compose up --build
```

Notes:
- Compose resource settings (`deploy.resources`) are useful for shape planning but runtime enforcement depends on Docker mode.
- For FinOps baselines, treat these as a declared intent profile before cluster-level scheduling.

### 2) Terraform (AWS ECS or EC2)

The Terraform path is toggle-driven through `deployment_target`:
- `ecs`: builds ECS cluster + Fargate task/service resources per service.
- `ec2`: builds EC2 launch templates + autoscaling groups per service.

Example:

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform plan -var="deployment_target=ecs"
```

To switch:

```bash
terraform plan -var="deployment_target=ec2"
```

FinOps tags are defined in `local.common_tags` and propagated across resources to support allocation, governance, and FOCUS-aligned downstream reporting pipelines.

### 3) Kubernetes Manifests

Use this as an alternative target for replica-based scaling .

```bash
cd kubernetes
kubectl apply -k .
```

Included:
- Requests/limits per deployment
- Separate services for traffic and internal dependencies
- HPAs for `api` and `worker`

## CI/CD (GitLab)

Pipeline file: `.gitlab-ci.yml`

Current jobs:
- `lint:k8s`: renders kustomize output.
- `terraform:fmt`: validates Terraform formatting.
- `terraform:plan:ecs`: creates an ECS plan artifact.
- `deploy:k8s` (manual): applies Kubernetes manifests.
- `deploy:terraform:ecs` (manual): applies ECS-target Terraform.

How to extend:
- Add `plan:ec2` job by passing `-var="deployment_target=ec2"`.
- Add environment jobs (`dev`, `staging`, `prod`) with environment-scoped variables.
- Add policy checks (OPA/Conftest, tfsec, or checkov) in `validate`.

## Example Application Code

- `services/api`: minimal Axum HTTP service exposing:
  - `GET /healthz`
  - `GET /cost-hint`
- `services/worker`: minimal async worker loop useful for autoscaling and synthetic workload generation.

These are intentionally small and can be replaced with your real service logic while preserving the same infrastructure paths.

## FinOps and FOCUS Notes

This example is designed so cost analysis can combine:
- **Declared capacity**: Kubernetes requests/limits, ECS task CPU/memory, EC2 instance types.
- **Runtime scale**: HPA replica changes and autoscaling group desired capacities.
- **Allocation metadata**: cost center, environment, owner, and workload tags.
# Production environment (Terraform root)

State key: `env/prod/terraform.tfstate` (S3 backend with native lock files).

Shared VPC, Production public subnet (Development subnet index `1`), shared ECR, and the GitHub Actions role name are read from the **Development** remote state. This root does not duplicate those resources.

**Production compute is enabled** (`enable_compute = true` by default).

## Managed in this root

| Resource | Status |
|---|---|
| Production EC2 IAM role and instance profile | Always created |
| Production SSM deployment document (`meadp-deploy-platform-demo-prod`) | Always created |
| Production EC2 + security group | When `enable_compute = true` |
| Production CloudWatch alarms + log group | When `enable_compute = true` (same apply as compute) |
| GitHub Actions Production `ssm:SendCommand` policy | When `enable_compute = true` (scoped to Production document + instance) |

## What this root does **not** manage

- Shared VPC / IGW / route tables / ECR / GitHub OIDC role (Development root).
- Automatic Production deploys (promotion is a **manual** `platform-demo` workflow).
- Infrastructure Terraform GitHub Actions (not implemented in this repository).

## Deployment path

```
Manual promote-prod workflow in platform-demo
  → OIDC assume shared GitHub Actions role
  → verify operator expected digest vs actual ECR digest
  → ssm:SendCommand → meadp-deploy-platform-demo-prod
       → Production EC2 pulls from shared ECR
       → pull-before-replace, local /health checks, rollback on failure
       → container binds 127.0.0.1:8000:8000 (no inbound SG rule)
```

The Production document mirrors Development: `ImageTag` must match `^[0-9a-f]{40}$`, ECR login via the instance role, pull-before-replace, and restore of the previous container if health checks fail.

Production **rollback has not been deliberately tested**; Development has.

## Before apply

1. Development root must already be applied so remote-state outputs exist (VPC, subnet index 1, ECR, `github_actions_role_name`).
2. Review plan carefully — Production SendCommand permissions attach to the shared GitHub Actions role from Development state.

## `enable_compute`

With the default `true`, apply provisions Production EC2 (egress-only SG), CloudWatch alarms/log group, and the Production-scoped SendCommand policy together.

To skip compute creation without editing code: `-var="enable_compute=false"`.

## Usage

```powershell
terraform init
terraform validate
terraform plan
# apply only after reviewing the plan
```

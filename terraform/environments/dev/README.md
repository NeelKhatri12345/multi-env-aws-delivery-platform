# Development environment (Terraform root)

State key: `env/dev/terraform.tfstate` (S3 backend with native lock files).

This root owns **shared platform networking and registry**, the **GitHub Actions OIDC role**, and **all Development-specific** compute/monitoring/deployment resources. Production consumes shared outputs through remote state — it does not recreate them.

## What this root manages

| Component | Notes |
|---|---|
| Shared VPC + two public subnets + IGW + public route table | Subnet `0` = Development compute; subnet `1` = Production compute |
| Shared ECR repository | Immutable tags, scan on push, AES256, untagged lifecycle expiry |
| Development EC2 IAM role / instance profile | SSM core + scoped ECR pull |
| Development EC2 + security group | No inbound rules; Docker via `user_data.sh`; IMDSv2; encrypted gp3 |
| Development CloudWatch | CPU + status-check alarms; reserved application log group (no agent shipping) |
| GitHub Actions OIDC role | Trust only in the module; ECR push + Dev SSM policies attached here |
| Development SSM deploy document | `meadp-deploy-platform-demo` — pull-before-replace, health check, rollback |

## What this root does **not** manage

- Production EC2 IAM role, Production EC2, Production CloudWatch, or Production SSM document (Production root).
- Infrastructure GitHub Actions Terraform workflows (empty placeholders at repo root).
- Application source or CI YAML (`platform-demo` repository).

## Networking defaults

| Setting | Default |
|---|---|
| Region | `ap-south-1` |
| VPC CIDR | `10.0.0.0/16` |
| Public subnets | `10.0.1.0/24`, `10.0.2.0/24` in the first two AZs |
| NAT Gateway / private subnets | Not created |

## Operational notes

- Application containers bind to `127.0.0.1:8000` on the host; health checks are local. There is no inbound app port on the security group.
- Deployments are triggered from `platform-demo` CI via `ssm:SendCommand` after images are pushed to the shared ECR repository.
- Rollback behavior lives in the SSM document and has been deliberately tested in Development.

## Usage

```powershell
terraform init
terraform validate
terraform plan
# apply only after reviewing the plan
```

Ensure the bootstrap state bucket already exists and this root’s backend configuration points at it before the first remote-backed init.

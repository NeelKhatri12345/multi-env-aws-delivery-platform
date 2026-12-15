# Production environment (Terraform root)

Separate state at `env/prod/terraform.tfstate`. Shared VPC, production subnet (index 1), and ECR are read from the **development** remote state—nothing duplicated here.

**Production compute remains disabled (`enable_compute = false`).** No production EC2 instance exists today.

## Managed in this root

| Resource | Status |
|----------|--------|
| Production EC2 IAM role and instance profile (`meadp-prod-ec2-ssm`) | **Always created** |
| Production SSM deployment document (`meadp-deploy-platform-demo-prod`) | **Always created** (independent of compute; it is just an SSM artifact) |
| Production EC2 + security group | Gated — created only when `enable_compute = true` |
| Production CloudWatch alarms + log group | Gated — created only when `enable_compute = true`, in the **same apply** as compute |
| GitHub Actions production `ssm:SendCommand` policy | Gated — created only when `enable_compute = true` (scoped to the real instance ARN) |

## Deployment architecture (Phase 8B)

```
GitHub Actions (meadp-github-actions-platform-demo, role reused from dev remote state)
  └─ ssm:SendCommand → meadp-deploy-platform-demo-prod (this root)
       targets → production EC2 instance (when enabled)
            └─ pulls from shared ECR (meadp/platform-demo-fastapi-app)
            └─ deploys via the same hardened rollback/health-check script as dev
            └─ binds to 127.0.0.1:8000:8000 only (no inbound security-group rule)
```

The production deployment document mirrors the dev implementation: schema 2.2, `ImageTag` restricted to `^[0-9a-f]{40}$`, `timeoutSeconds: '600'`, ECR login via the instance role, pull-before-replace, APP_VERSION=ImageTag, 30×2s health checks, and safe rollback that never deletes a working previous container before the new one is verified healthy.

The GitHub Actions role's production `SendCommand` permission is scoped to exactly this document's ARN and the exact production instance ARN — it does **not** exist at all while `enable_compute = false`, and it never references the development instance.

## Before apply

Ensure development state outputs exist (`terraform apply` in `terraform/environments/dev`), including `github_actions_role_name` (used here via remote state, not duplicated).

## Launch production EC2

Set `enable_compute = true` in a `.tfvars` file or CLI when ready. This single flag simultaneously provisions, in one apply:

- The production EC2 instance and security group (no inbound rules).
- Production CloudWatch alarms (CPU, status check) and application log group.
- The production-scoped GitHub Actions `ssm:SendCommand` policy.

Until then, only IAM, the SSM deployment document, and remote-state references exist.
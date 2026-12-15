# IAM Design — Roles, OIDC, and Least Privilege

## Purpose

This document describes the **planned IAM model** for the Multi-Environment AWS Delivery Platform: who assumes which roles, how **GitHub OIDC** trust is established, and how permissions are separated between **infrastructure automation** and **application delivery**. It does **not** include final IAM policy JSON; those are produced in Phase 1 alongside Terraform.

---

## Goals

| Goal | Approach |
|------|----------|
| No long-lived AWS keys in GitHub | OIDC federation only for CI/CD |
| Blast-radius containment | Separate roles for infra vs app pipelines; separate scoping per environment where practical |
| Least privilege | Action and resource constraints on S3 state keys, ECR repositories, SSM documents, and tagged EC2 instances |
| Auditable access | CloudTrail for `AssumeRoleWithWebIdentity` and role session names including GitHub run ID |

---

## Identity providers and trust

### GitHub OIDC provider (AWS)

A single **IAM OIDC identity provider** for GitHub (`token.actions.githubusercontent.com`) is registered in the AWS account. Multiple IAM roles trust this provider with **distinct trust policy conditions**.

Typical condition keys (exact values set in Phase 1):

| Condition | Usage |
|-----------|--------|
| `StringEquals` on `token.actions.githubusercontent.com:aud` | Must match `sts.amazonaws.com` |
| `StringLike` on `token.actions.githubusercontent.com:sub` | Restrict to `repo:<org>/<repo>:ref:refs/heads/main` or environment subjects |

### Trust boundaries by repository

```mermaid
flowchart LR
  GH_INFRA[GitHub: multi-env-aws-delivery-platform]
  GH_APP[GitHub: platform-demo-fastapi-app]
  OIDC[IAM OIDC provider]
  R_INFRA[IAM role: github-infra-terraform]
  R_APP[IAM role: github-app-delivery]
  R_BOOT[IAM role: optional bootstrap]

  GH_INFRA --> OIDC
  GH_APP --> OIDC
  OIDC --> R_INFRA
  OIDC --> R_APP
  GH_INFRA -.->|one-time bootstrap only| R_BOOT
```

---

## Planned IAM roles

### 1. `github-infra-terraform` (CI/CD — infrastructure pipeline)

**Assumed by:** GitHub Actions in Repository 1 only.

**Responsibilities:**

| Area | Permissions (conceptual) |
|------|---------------------------|
| Terraform state | List/Get/Put/Delete on **specific S3 prefix** for state and lock objects |
| Networking | Manage VPC, subnets, IGW, route tables, security groups in scope |
| Compute | Manage EC2 instances and related resources defined in Terraform |
| IAM (chicken-and-egg) | Create/update **only** roles and policies managed by Terraform modules (naming prefix / path constraint); no arbitrary `iam:*` |
| ECR | Create repositories and lifecycle policies if defined in IaC |
| SSM | Manage documents/associations **if** defined as infrastructure |
| CloudWatch | Alarms and log groups defined in Terraform |

**Environment split:**

| Variant | Trust condition | Permission scope |
|---------|-----------------|------------------|
| Plan (PR) | PR refs from platform repo | Read-heavy: `plan` needs refresh + state read; deny state write optional |
| Apply dev | Default branch or `environment: development` | State write for dev key; apply to dev-tagged resources |
| Apply prod | `environment: production` + approval | State write for prod key; apply to prod-tagged resources |

*Implementation note:* This may be one role with ABAC/tag conditions or separate roles per environment; see open decisions.

---

### 2. `github-app-delivery` (CI/CD — application pipeline)

**Assumed by:** Reusable workflow invoked from application repositories (trust must list each allowed app repo or use a pattern approved by security).

**Responsibilities:**

| Area | Permissions (conceptual) |
|------|---------------------------|
| ECR | `GetAuthorizationToken` (account-wide, standard pattern); push/pull only on designated repository ARNs |
| SSM | `SendCommand`, `GetCommandInvocation`, `ListCommandInvocations` on platform deployment documents; targets limited to EC2 instances with specific tags (`Environment=dev|prod`, `Platform=delivery`) |
| EC2 | `DescribeInstances` (filter by tags) if instance IDs are resolved at runtime |
| SSM Parameter Store | Read non-secret deployment parameters (optional, read-only paths) |

**Must not:**

- Write Terraform state to S3
- Modify VPC, IAM, or unrrelated EC2 instances
- Pass role to arbitrary AWS accounts

**Environment split:**

| Session | Trust | Scope |
|---------|-------|-------|
| Dev deploy | App repo + default branch or dev environment | ECR push; SSM to dev instance tags |
| Prod deploy | App repo + `environment: production` | ECR pull or push per policy; SSM to prod instance tags only |

Image promotion should use **digest**, not mutable tags, for authorization decisions in deployment scripts.

---

### 3. `ec2-platform-instance` (EC2 instance profile)

**Attached to:** Development and production Docker host instances.

**Responsibilities:**

| Area | Permissions (conceptual) |
|------|---------------------------|
| SSM | `AmazonSSMManagedInstanceCore` (managed policy or equivalent minimal custom) |
| ECR | Pull images from allowed repositories only |
| CloudWatch | Put logs/metrics via agent (log group ARNs scoped) |

**Must not:**

- Push to ECR
- Modify other instances
- Access Terraform state bucket

Separate instance profiles for **dev** and **prod** are recommended so a compromised dev host cannot pull production-only images if policies differ.

---

### 4. Optional: `terraform-state-bootstrap` (break-glass / one-time)

**Assumed by:** Highly restricted manual or one-shot pipeline job.

**Responsibilities:** Create S3 bucket, bucket policy, encryption, and optionally initial OIDC provider if not created manually.

**Lifecycle:** Disable or remove trust after bootstrap; document in runbook.

This role is optional if the state bucket is created organizationally outside the project.

---

## OIDC trust relationship summary

| Role | Trusted subject pattern (conceptual) | GitHub environment |
|------|--------------------------------------|--------------------|
| `github-infra-terraform` | `repo:<org>/multi-env-aws-delivery-platform:*` | `production` for prod apply |
| `github-app-delivery` | `repo:<org>/platform-demo-fastapi-app:*` (+ future app repos) | `production` for prod deploy |

Adding a new application repository requires **platform team** update to trust policy (or shared app-repo org pattern) and ECR repository allow list.

```mermaid
sequenceDiagram
  participant GHA as GitHub Actions job
  participant GHID as GitHub OIDC issuer
  participant STS as AWS STS
  participant Role as IAM role

  GHA->>GHID: Request OIDC token (aud, sub, ref)
  GHID-->>GHA: JWT
  GHA->>STS: AssumeRoleWithWebIdentity
  STS->>STS: Validate issuer + trust conditions
  STS-->>GHA: Temp creds
  GHA->>Role: Session tagged with repo/ref/run_id
```

---

## Least-privilege design patterns

| Pattern | Application |
|---------|-------------|
| Resource ARN scoping | S3 state: `arn:aws:s3:::bucket/env/dev/*` vs `.../env/prod/*` |
| Tag-based ABAC | EC2 and SSM commands restricted to `Environment` and `Project` tags |
| Permission boundaries | Optional on CI roles to cap maximum permissions |
| Deny statements | Explicit deny on `s3:*` state bucket for app role; deny `iam:CreateUser` on all CI roles |
| Separation of duties | Developers cannot approve production GitHub environment and cannot assume infra apply role without membership in platform team |
| No static keys | Repositories store no `AWS_ACCESS_KEY_ID`; runners use OIDC only |

---

## IAM ownership and change process

| Change | Owner | Review |
|--------|-------|--------|
| New OIDC-trusted app repo | Platform team | Security review |
| Terraform-managed IAM policy updates | Platform team via infra PR | Checkov + plan review |
| EC2 instance profile permissions | Platform team | Infra PR |
| Emergency privilege elevation | Break-glass procedure | Post-incident review |

Application developers **do not** commit IAM policies; they consume role ARNs and regions as **workflow inputs** supplied by the platform team.

---

## Service-to-role matrix

| AWS service | Infra CI role | App CI role | EC2 instance profile |
|-------------|---------------|-------------|----------------------|
| S3 (state) | Read/write (scoped keys) | No access | No access |
| VPC / IGW / SG | Manage via Terraform | No access | No access |
| EC2 | Provision via Terraform | Describe (tag-filtered) | N/A (on instance) |
| ECR | Manage repos (IaC) | Push/pull (app repos) | Pull only |
| SSM | Manage docs (if IaC) | SendCommand to deploy | Core for agent |
| CloudWatch | Alarms/logs (IaC) | Optional read for gates | Agent publish |
| IAM | Limited to Terraform module paths | None | None |

---

## Security scanning alignment

| Tool | IAM relevance |
|------|----------------|
| Checkov | Will flag overly broad `*` actions and missing OIDC conditions in Phase 1 policies |
| Gitleaks | Prevents accidental commit of access keys that would bypass OIDC model |
| Trivy | Independent of IAM; ensures images deployed via SSM meet vulnerability policy |

---

## Open decisions (Phase 1)

| Topic | Options |
|-------|---------|
| Single vs dual infra roles | One role with conditions vs `github-infra-plan` and `github-infra-apply` |
| App role per environment | One role with tag conditions vs `github-app-dev` and `github-app-prod` |
| ECR resource layout | Per-app repository with IAM `ecr:ResourceTag` vs naming convention |
| Cross-account | Single account for v1; multi-account landing zone later |

---

## Related documents

- [Architecture overview](./architecture.md)
- [Pipeline design](./pipeline-design.md)
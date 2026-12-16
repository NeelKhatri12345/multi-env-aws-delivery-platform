# IAM Design — Roles, OIDC, and Least Privilege

As-built IAM model for the Multi-Environment AWS Delivery Platform. Permissions described here match the Terraform in this repository and the workflows in [`platform-demo`](https://github.com/NeelKhatri12345/platform-demo).

Related documents: [architecture.md](./architecture.md) · [pipeline-design.md](./pipeline-design.md)

---

## Goals (as implemented)

| Goal | Approach |
|---|---|
| No long-lived AWS keys in GitHub | Application CI uses GitHub OIDC → `AssumeRoleWithWebIdentity` only |
| Environment separation on hosts | Separate Development and Production EC2 instance roles/profiles |
| Scoped CI permissions | One shared GitHub Actions role with inline policies for ECR push and environment-scoped `ssm:SendCommand` |
| Auditable federation | Trust limited to a specific GitHub repository subject (`sub`) and audience (`aud`) |

There is **no** implemented GitHub Actions IAM role for Terraform plan/apply in this repository. Infrastructure changes are applied from an operator workstation. Infrastructure CI workflows are empty placeholders.

---

## Identity provider and trust

### GitHub OIDC provider

The Terraform module **reads an existing** `aws_iam_openid_connect_provider` for GitHub (`token.actions.githubusercontent.com`). It does **not** create the provider.

### GitHub Actions IAM role (application)

Owned by the **Development** Terraform root via `module.github-actions-oidc`.

| Trust element | Implementation |
|---|---|
| Action | `sts:AssumeRoleWithWebIdentity` |
| Federated principal | Existing GitHub OIDC provider ARN |
| Audience (`aud`) | Exact `StringEquals` match (default `sts.amazonaws.com`) |
| Subject (`sub`) | Exact `StringEquals` match for the `platform-demo` repository’s `main` branch subject |

The OIDC provider itself does **not** grant AWS permissions. Permissions are attached to the IAM role that STS returns temporary credentials for.

```mermaid
sequenceDiagram
  participant GHA as GitHub Actions platform-demo
  participant STS as AWS STS
  participant Role as GitHub Actions IAM role

  GHA->>STS: AssumeRoleWithWebIdentity OIDC JWT
  STS->>STS: Validate issuer aud and sub
  STS-->>GHA: Temporary credentials for role
  GHA->>Role: Use role permissions ECR and SSM
```

---

## Implemented principals

### 1. GitHub Actions role (shared for Development deploy and Production promotion)

**Assumed by:** `platform-demo` GitHub Actions workflows only.

**Attached policies (inline, from environment roots):**

| Policy (conceptual) | Owner root | Permissions |
|---|---|---|
| ECR push | Development | `ecr:GetAuthorizationToken` on `*` (AWS API requirement); layer/image push and `BatchGetImage` scoped to the shared repository ARN |
| Development SSM deploy | Development | `ssm:SendCommand` on the Development deploy document ARN **and** the Development instance ARN; `ssm:GetCommandInvocation` on `*` |
| Production SSM deploy | Production (when compute enabled) | `ssm:SendCommand` on the Production deploy document ARN **and** the Production instance ARN; `ssm:GetCommandInvocation` on `*` |

**Important accuracy notes:**

- Development and Production do **not** use separate GitHub IAM deployment roles. Both use this **one shared role**.
- This role does **not** manage Terraform state, VPC, or other infrastructure APIs.
- `ecr:GetAuthorizationToken` and `ssm:GetCommandInvocation` use resource `*` because those APIs are not meaningfully resource-ARN-scoped; repository and SendCommand targets are still constrained where the API allows.

### 2. Development EC2 instance role + profile

Owned by the **Development** root (`modules/iam` with Development prefix).

| Attachment | Purpose |
|---|---|
| `AmazonSSMManagedInstanceCore` | SSM Agent / Run Command / Session Manager capability |
| Inline ECR pull policy | `ecr:GetAuthorizationToken` on `*`; `BatchCheckLayerAvailability`, `GetDownloadUrlForLayer`, `BatchGetImage` on the shared repository ARN |

**Must not (and does not):** push to ECR, write Terraform state, or manage unrelated instances.

### 3. Production EC2 instance role + profile

Owned by the **Production** root (same IAM module pattern, Production prefix). Same SSM core + scoped ECR pull model as Development. Development does **not** manage this role.

---

## Service-to-role matrix (as built)

| AWS capability | Operator / Terraform CLI | GitHub Actions role | Dev EC2 profile | Prod EC2 profile |
|---|---|---|---|---|
| Terraform state S3 | Yes (operator) | No | No | No |
| VPC / EC2 / IAM IaC | Yes (operator) | No | No | No |
| ECR push | No | Yes (shared repo) | No | No |
| ECR pull | No | Read as needed for digest checks | Yes | Yes |
| SSM SendCommand (deploy docs) | Optional manual | Yes (scoped per env) | N/A (target) | N/A (target) |
| CloudWatch Agent publish | No | No | No (not configured) | No (not configured) |

---

## What is not implemented

| Planned in early design docs | Current status |
|---|---|
| Separate `github-infra-terraform` CI role | Not implemented |
| Separate Dev/Prod GitHub deployment roles | Not implemented — one shared app role |
| CloudWatch Agent permissions on instance profiles | Not implemented — log groups exist, shipping does not |
| Checkov/Gitleaks/Trivy gating IAM changes | Not implemented |

---

## Ownership and change process

| Change | Where |
|---|---|
| GitHub OIDC trust / role | Development Terraform root + `github-actions-oidc` module |
| ECR push / Dev SSM policies | Development root Terraform |
| Prod SSM SendCommand policy | Production root Terraform (gated with compute) |
| EC2 instance profiles | Respective environment roots via `modules/iam` |

Application developers do not commit IAM policies; they consume the role through workflow configuration in `platform-demo`.

# Pipeline Design — Infrastructure and Application Delivery

## Purpose

This document defines **two independent GitHub Actions pipelines**: one for **AWS infrastructure** (Repository 1 only) and one for **application delivery** (application repository plus reusable workflows from Repository 1). Each pipeline has distinct triggers, stages, and AWS interactions so that infrastructure operations are not executed during application builds and vice versa.

---

## Design principles

| Principle | Implementation |
|-----------|----------------|
| Separation of concerns | Infra workflow runs only in `multi-env-aws-delivery-platform`; app workflow runs in app repos |
| Least privilege | Distinct OIDC IAM roles for Terraform vs ECR/SSM |
| Shift-left security | Checkov on IaC; Gitleaks on source; Trivy on images |
| Promotion safety | Production deploy uses the same image **digest** verified in development |
| Human gates | PR review + plan for infra; environment protection for production apply and prod deploy |

---

## Pipeline comparison

| Attribute | Infrastructure pipeline | Application pipeline |
|-----------|-------------------------|----------------------|
| **Repository** | `multi-env-aws-delivery-platform` | `platform-demo-fastapi-app` (and future apps) |
| **Trigger** | PR and push to default branch on `terraform/**`, workflows, IAM-related paths | PR and push on application code; reusable workflow on merge to deploy branches |
| **OIDC role** | Infra Terraform role | App delivery role |
| **Primary AWS APIs** | S3 (state), EC2, VPC, IAM, ECR (repo creation), SSM (optional setup) | ECR (push), SSM (Run Command / document), STS |
| **Does not run** | Docker build, Trivy, Gitleaks, app unit tests | `terraform apply`, Checkov on platform Terraform |

---

## Infrastructure pipeline

### Responsibilities

- Enforce Terraform formatting and validation.
- Scan IaC with **Checkov** before merge.
- Produce **Terraform plan** artifacts on pull requests for human review.
- Apply approved changes after merge; require **additional approval** for production-impacting applies when configured.

### Triggers (planned)

| Event | Behavior |
|-------|----------|
| Pull request | `fmt`, `validate`, Checkov, `plan` (dev and/or prod workspaces depending on changed paths) |
| Push to default branch | `apply` for development; production apply only via protected environment or manual workflow_dispatch with approvers |
| workflow_dispatch | Optional planned apply or drift check |

Path filters should limit runs to Terraform, workflow definitions that affect infra, and IAM/OIDC templates—not application-only script changes unless they affect deployed infrastructure.

### Stage breakdown

| Stage | Tool / action | AWS interaction |
|-------|---------------|-----------------|
| 1. Format | `terraform fmt -check` | None |
| 2. Validate | `terraform validate` | None |
| 3. Security scan | Checkov | None (reads Terraform locally) |
| 4. Plan (PR) | `terraform plan` | **Read** S3 state; **read** current AWS resources for refresh |
| 5. Review | GitHub PR review | None |
| 6. Apply (merge) | `terraform apply` | **Write** AWS resources; **write** S3 state |
| 7. Production approval | GitHub `environment: production` (or equivalent) | Gates apply to production workspace |

### Infrastructure pipeline diagram

```mermaid
flowchart TD
  START([PR or push to platform repo]) --> PATH{Infra paths changed?}
  PATH -->|No| SKIP([Skip infra pipeline])
  PATH -->|Yes| FMT[Terraform fmt check]
  FMT --> VAL[terraform validate]
  VAL --> CK[Checkov scan]
  CK --> CKF{Checkov pass?}
  CKF -->|No| FAIL1([Fail — block merge])
  CKF -->|Yes| PLAN[terraform plan]
  PLAN --> ART[Upload plan artifact]
  ART --> PRREV{Pull request?}
  PRREV -->|Yes| HUMAN[Reviewer inspects plan]
  HUMAN --> MERGE{Merged?}
  PRREV -->|No| MERGE
  MERGE -->|No| WAIT([Wait])
  MERGE -->|Yes| ENV{Target environment}
  ENV -->|Development| APPLY_DEV[terraform apply dev]
  ENV -->|Production| APPR[Production approval]
  APPR --> APPLY_PROD[terraform apply prod]
  APPLY_DEV --> DONE([Complete])
  APPLY_PROD --> DONE
```

### AWS interactions (infrastructure)

| Service | Plan | Apply |
|---------|------|-------|
| S3 | Get/List state object; read lock file | Put state; manage lock file |
| EC2, VPC, IAM, ECR (repo resources) | Describe APIs for refresh | Create/Update/Delete per Terraform |
| CloudWatch | Optional describe for alarms/logs resources | Create/update alarms/log groups if defined in Terraform |
| SSM | Optional describe | Create/update associations/documents if defined in Terraform |

The infrastructure role **must not** need ECR `BatchCheckLayerAvailability` for application image pushes unless Terraform manages repositories and policies only.

---

## Application pipeline

### Responsibilities

- Build and test the application in the **application repository**.
- Scan source for secrets (**Gitleaks**).
- Build Docker image and scan with **Trivy**.
- Authenticate via **OIDC** and push to **ECR**.
- Deploy to **development** EC2 via **SSM**, run **health checks**.
- Promote **same digest** to **production** after approval.

### Triggers (planned)

| Event | Behavior |
|-------|----------|
| Pull request | Unit tests, Gitleaks; optional non-deploy build |
| Push to default branch | Full pipeline through dev deploy and health check |
| workflow_dispatch / manual | Redeploy specific digest or rollback (inputs) |

The thin workflow in the app repo uses `workflow_call` to the reusable workflow hosted in Repository 1, passing inputs such as `environment`, `image_tag`, and `platform_config_path`.

### Stage breakdown

| Stage | Location | Tool / action | AWS interaction |
|-------|----------|---------------|-----------------|
| 1. Source checkout | App repo | `actions/checkout` | None |
| 2. Application testing | App repo | pytest / app test runner | None |
| 3. Gitleaks | App repo | Gitleaks action | None |
| 4. Docker image creation | App repo | `docker build` | None |
| 5. Trivy image scanning | App repo | Trivy | None (local scan); optional ECR scan policy later |
| 6. AWS OIDC authentication | Reusable workflow | `aws-actions/configure-aws-credentials` | STS AssumeRoleWithWebIdentity |
| 7. ECR image publishing | Reusable workflow | `docker push` | ECR PutImage |
| 8. Automated dev deployment | Reusable workflow | SSM Run Command / custom document | SSM, EC2 (target instance) |
| 9. Application health checks | Reusable workflow | Script via SSM or HTTP from runner to instance | SSM / optional HTTP to app port |
| 10. Production promotion | Reusable workflow | Approval gate + redeploy same digest | SSM on prod EC2 |
| 11. Production approval | GitHub environment | Required reviewers | None |

### Application pipeline diagram

```mermaid
flowchart TD
  START([Push / PR in app repo]) --> TEST[Unit tests]
  TEST --> TESTF{Tests pass?}
  TESTF -->|No| FAIL([Fail])
  TESTF -->|Yes| GL[Gitleaks]
  GL --> GLF{Secrets found?}
  GLF -->|Yes| FAIL
  GLF -->|No| PR{Pull request only?}
  PR -->|Yes| OK([Success — no deploy])
  PR -->|No| BUILD[Docker build]
  BUILD --> TRV[Trivy scan]
  TRV --> TRVF{Critical vulns policy}
  TRVF -->|Block| FAIL
  TRVF -->|Pass| OIDC[OIDC assume app role]
  OIDC --> PUSH[Push image to ECR]
  PUSH --> DIG[Record image digest]
  DIG --> SSM_DEV[SSM deploy — development EC2]
  SSM_DEV --> HC[Health check]
  HC --> HCF{Healthy?}
  HCF -->|No| FAIL
  HCF -->|Yes| PROD_G[Production approval]
  PROD_G --> SSM_PROD[SSM deploy — production EC2 same digest]
  SSM_PROD --> HC2[Health check prod]
  HC2 --> DONE([Complete])
```

### AWS interactions (application)

| Service | Operation | Notes |
|---------|-----------|-------|
| STS | AssumeRoleWithWebIdentity | GitHub OIDC |
| ECR | GetAuthorizationToken, BatchCheckLayerAvailability, PutImage | Push only to allowed repositories |
| SSM | SendCommand, GetCommandInvocation, optional GetParameter | Deployment and logs |
| EC2 | DescribeInstances (optional) | Resolve instance IDs by tags if not passed as inputs |
| CloudWatch Logs | Via SSM output or agent | Operational visibility |

The application role **must not** have `s3:PutObject` on Terraform state keys or broad `iam:*` permissions.

---

## Workflow artifacts and contracts

| Artifact | Producer | Consumer |
|----------|----------|----------|
| Terraform plan file | Infrastructure pipeline | PR reviewers |
| Container image digest | Application pipeline | Dev deploy, prod promotion, rollback |
| Checkov report | Infrastructure pipeline | PR comments / SARIF |
| Trivy report | Application pipeline | PR comments / SARIF |
| Platform config file | Application repo | Reusable workflow (ports, container name, health URL) |

Reusable workflow **inputs/outputs** (to be implemented in Phase 1) should be documented in Repository 1 implementation docs; Phase 0 fixes the semantic contract: digest-based promotion and environment-scoped deploy targets.

---

## Failure handling

| Failure | Pipeline | Expected behavior |
|---------|----------|-------------------|
| Checkov critical | Infrastructure | Block merge |
| Terraform plan drift on PR | Infrastructure | Block merge until addressed or acknowledged per policy |
| Gitleaks finding | Application | Block merge |
| Trivy policy violation | Application | Block merge or deploy per severity policy |
| Health check failed after dev deploy | Application | Fail workflow; do not offer prod promotion |
| SSM command failed | Application | Surface stderr in workflow logs; optional automatic rollback to previous digest |

---

## What each repository hosts

| Workflow type | `multi-env-aws-delivery-platform` | `platform-demo-fastapi-app` |
|---------------|-----------------------------------|-----------------------------|
| Infrastructure CI/CD | Yes | No |
| Reusable `workflow_call` for deploy | Yes (callable) | No |
| Caller workflow | No | Yes |
| Checkov | Yes | No |
| Gitleaks / Trivy / app tests | No | Yes |

---

## Related documents

- [Architecture overview](./architecture.md)
- [IAM design](./iam-design.md)
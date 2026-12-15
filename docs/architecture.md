# Multi-Environment AWS Delivery Platform — Architecture

## Document status

| Item | Value |
|------|--------|
| Phase | 0 — Architecture and project planning |
| Version | 1.0 (EC2 + Docker) |
| Scope | Documentation only; no infrastructure code in this phase |

---

## Project overview

The **Multi-Environment AWS Delivery Platform** is a Terraform-driven AWS infrastructure provisioning and application delivery system. It automates:

- **Infrastructure lifecycle** across development and production (VPC, compute, IAM, registries, state, observability).
- **Application delivery** for containerized workloads deployed to EC2 via Docker, without requiring application teams to author Terraform.

**Technology stack:** AWS, Terraform, GitHub Actions, Docker, Linux, Bash, AWS IAM and OIDC, Amazon EC2, Amazon ECR, AWS Systems Manager (SSM), Amazon S3, Amazon CloudWatch, Checkov, Trivy, Gitleaks.

---

## Problem statement

Teams operating multiple environments often face:

| Challenge | How this platform addresses it |
|-----------|----------------------------------|
| Duplicated or divergent infra definitions | Centralized Terraform modules and environment configs in the platform repository |
| Unsafe or opaque production changes | Separate pipelines, PR-based Terraform plan, production approval gates |
| Application teams owning cloud primitives | Two-repo model: platform owns infra; apps consume reusable deployment workflows |
| Weak supply-chain controls | Checkov (IaC), Gitleaks (secrets), Trivy (images) in the appropriate pipelines |
| Inconsistent dev/prod promotion | Same verified image digest promoted to production after health checks |

Version 1 intentionally limits scope to **Docker on EC2** in a **single AWS region**, with clear extension points for RDS, Lambda, ECS, and EKS later.

---

## Two-repository architecture

```mermaid
flowchart TB
  subgraph repo1["Repository 1: multi-env-aws-delivery-platform"]
    TF[Terraform modules and env configs]
    INFRA_CI[Infrastructure CI/CD workflows]
    APP_WF[Reusable application deployment workflows]
    IAM_CFG[IAM and OIDC configuration]
    SCRIPTS[SSM deploy, health-check, rollback scripts]
    DOCS[Architecture and implementation docs]
  end

  subgraph repo2["Repository 2: platform-demo-fastapi-app (future)"]
    APP[FastAPI application source]
    TESTS[Unit tests and Dockerfile]
    PLAT_CFG[Platform configuration file]
    APP_CI[Thin GitHub Actions workflow]
  end

  PE[Platform Engineering / DevOps team] --> repo1
  AD[Application developers] --> repo2
  APP_CI -->|calls reusable workflow| APP_WF
  INFRA_CI --> AWS[(AWS account)]
  APP_WF --> AWS
```

### Repository 1: `multi-env-aws-delivery-platform`

Maintained by **Platform Engineering / DevOps**. Contains Terraform, infrastructure and reusable application delivery automation, IAM/OIDC, operational scripts, and documentation.

### Repository 2: `platform-demo-fastapi-app` (planned)

Maintained by **application developers**. Contains the sample FastAPI app, tests, Dockerfile, platform config, and a minimal workflow that invokes Repository 1’s reusable application deployment workflow.

**Principle:** Application repositories do not contain Terraform for shared platform infrastructure.

---

## Responsibilities

| Area | Platform team | Application developers |
|------|---------------|------------------------|
| VPC, subnets, IGW, security groups | Define and operate via Terraform | Consume; no direct changes |
| EC2 hosts (dev/prod) | Provision and patch baselines | Deploy containers only |
| ECR repositories | Create and lifecycle policies | Push images via CI (scoped IAM) |
| IAM roles and OIDC | Design and implement | Use provided workflow inputs only |
| Terraform state (S3 + locking) | Bucket, keys, backend config | N/A |
| Infrastructure pipeline | Own workflow and approvals | N/A |
| Application pipeline template | Own reusable workflow | Own app repo workflow that calls it |
| SSM deployment scripts | Author and version | Trigger via CI parameters |
| Health checks and rollback | Provide scripts and contracts | Configure app-specific probes in platform config |
| Application code and tests | Demo app optional | Own |
| Docker image contents | Baseline image hardening guidance | Own Dockerfile |

---

## AWS infrastructure architecture (Version 1)

Version 1 deploys **Docker containers on dedicated EC2 instances** per environment. The following AWS services are in scope; **RDS, Lambda, ECS, EKS, NAT Gateways, and Application Load Balancers are explicitly out of scope** for Version 1.

### Logical components

| Component | Purpose |
|-----------|---------|
| VPC | Isolated network for platform workloads |
| Subnets | Segregate development and production compute (minimum one subnet per environment; may share VPC) |
| Internet Gateway | Outbound access for image pulls and SSM/agent connectivity without NAT Gateway cost in v1 |
| Security groups | Least-privilege ingress (e.g. app port from approved CIDRs); egress for ECR, SSM, and updates |
| EC2 (development) | Docker host for non-production deployments |
| EC2 (production) | Docker host for production deployments |
| IAM roles | EC2 instance profiles, GitHub OIDC roles for infra and app pipelines |
| ECR | Container image registry (per-environment or shared repos with tagging policy — see assumptions) |
| S3 | Terraform remote state bucket with per-environment state keys |
| Systems Manager | Run deployment, health-check, and rollback documents/scripts on instances without SSH |
| CloudWatch | Logs and metrics for instances and deployment operations |

### High-level network and runtime view

```mermaid
flowchart LR
  subgraph internet["Internet"]
    GH[GitHub Actions]
    ECR_EP[ECR]
  end

  subgraph aws["Single AWS Region"]
    subgraph vpc["VPC"]
      IGW[Internet Gateway]
      subgraph dev["Development subnet"]
        EC2_DEV[EC2 + Docker]
      end
      subgraph prod["Production subnet"]
        EC2_PROD[EC2 + Docker]
      end
    end
    S3[(S3 state bucket)]
    SSM[Systems Manager]
    CW[CloudWatch]
  end

  GH -->|OIDC| IAM[IAM roles]
  IAM --> S3
  IAM --> ECR_EP
  IAM --> SSM
  SSM --> EC2_DEV
  SSM --> EC2_PROD
  EC2_DEV --> ECR_EP
  EC2_PROD --> ECR_EP
  EC2_DEV --> CW
  EC2_PROD --> CW
  dev --- IGW
  prod --- IGW
```

**Design note (Version 1):** Instances are placed in **public subnets** with controlled security groups and **no NAT Gateway**, to reduce cost while still allowing ECR pulls and SSM registration. Hardening (no unnecessary open ports, IMDSv2, minimal IAM on instances) is required. Private subnets plus VPC endpoints can be a future enhancement if compliance demands it.

### Environment separation

| Dimension | Development | Production |
|-----------|-------------|------------|
| Terraform state key | Distinct key under shared state bucket | Distinct key under shared state bucket |
| EC2 instance | Dedicated dev instance | Dedicated prod instance |
| Deploy trigger | Automatic after successful app pipeline on default branch (configurable) | Manual approval gate; same image digest as validated in dev |
| Configuration | Environment-specific Terraform variables and platform config | Stricter security groups and approval requirements |

State locking uses **S3 native locking** with `use_lockfile = true` (no DynamoDB lock table in Version 1 unless requirements change).

---

## CI/CD architecture overview

Two **independent** pipelines avoid cross-execution of unrelated steps (no Terraform in the app repo workflow beyond what the reusable workflow needs indirectly; no app builds in the infrastructure repository).

```mermaid
flowchart TB
  subgraph infra_pipe["Infrastructure pipeline — Repository 1 only"]
    I1[fmt / validate] --> I2[Checkov]
    I2 --> I3[Plan on PR]
    I3 --> I4[Human review]
    I4 --> I5[Apply on merge]
    I5 --> I6[Production approval if prod path]
  end

  subgraph app_pipe["Application pipeline — App repo + reusable workflow from Repository 1"]
    A1[Checkout / test] --> A2[Gitleaks]
    A2 --> A3[Docker build]
    A3 --> A4[Trivy]
    A4 --> A5[OIDC → ECR push]
    A5 --> A6[SSM deploy dev]
    A6 --> A7[Health check]
    A7 --> A8[Promote digest → prod approval]
    A8 --> A9[SSM deploy prod]
  end

  infra_pipe --> AWS_INFRA[(VPC, EC2, IAM, ECR, S3, SSM)]
  app_pipe --> AWS_APP[(ECR images, SSM on EC2)]
```

Detailed stage definitions: [pipeline-design.md](./pipeline-design.md).

---

## OIDC authentication

GitHub Actions authenticates to AWS using **OpenID Connect** (no long-lived access keys in repositories).

| Consumer | Typical AWS principal | Purpose |
|----------|----------------------|---------|
| Infrastructure workflow | IAM role (infra) | `terraform plan` / `apply`, state access, read-only vs write scoped by branch/environment |
| Application reusable workflow | IAM role (app) | ECR push, SSM send command / association, read deployment parameters |

Trust policies bind roles to:

- GitHub repository identity (`repo:org/multi-env-aws-delivery-platform` vs `repo:org/platform-demo-fastapi-app`).
- Optional claims: environment (`environment:production`), ref patterns for default branch and tags.

Session naming, audience (`sts.amazonaws.com`), and permission boundaries are defined in [iam-design.md](./iam-design.md).

---

## IAM responsibilities (summary)

IAM is the **control plane** between GitHub and AWS:

- **OIDC provider** for GitHub in the AWS account.
- **Pipeline roles** with least privilege for Terraform state, EC2/SSM/ECR operations.
- **EC2 instance profiles** for SSM connectivity, ECR pull, and CloudWatch agent.

Full role matrix and trust relationships: [iam-design.md](./iam-design.md). **Final IAM policy JSON is not part of Phase 0.**

---

## Terraform remote state management

| Aspect | Approach |
|--------|----------|
| Backend | S3 bucket (provisioned once; may be bootstrap stack or manual bootstrap — see assumptions) |
| State files | Separate object keys for development and production (e.g. `env/dev/terraform.tfstate`, `env/prod/terraform.tfstate`) |
| Locking | S3 native lock files (`use_lockfile = true`) |
| Access | Infrastructure OIDC role with key-prefix scoped permissions; no application pipeline write access to state |
| Secrets | No secrets in state; sensitive values via SSM Parameter Store or secrets manager in later phases if needed |

Drift detection strategy: scheduled or PR-triggered `terraform plan` in the infrastructure pipeline; alarm on non-empty plan in production (workflow design in Phase 1).

---

## Deployment and rollback

### Deployment flow (applications)

1. CI builds and scans image; pushes to ECR with immutable digest.
2. Reusable workflow invokes **SSM-based deployment** on the target EC2 instance (stop/remove old container, pull by digest, run new container with env from platform config / SSM).
3. **Health-check script** validates HTTP or process checks defined per application.
4. Production uses the **same digest** validated in development after approval.

### Rollback

- **Application rollback:** Redeploy previous known-good image digest via the same SSM path; workflow may support `rollback_to_digest` input.
- **Infrastructure rollback:** Revert Terraform commit and re-apply after plan review; for emergencies, manual state intervention is documented as break-glass (Phase 1 runbooks).

Platform-owned scripts in Repository 1 define the operational contract; application repos supply health-check endpoints and metadata via the platform configuration file.

---

## Monitoring and drift detection

| Signal | Mechanism |
|--------|-----------|
| Instance and Docker health | CloudWatch metrics/alarms; deployment health-check script |
| Logs | CloudWatch Logs from application container and SSM command output |
| Infrastructure drift | Terraform plan on PR and post-merge; optional scheduled plan job |
| Security posture | Checkov on infra PRs; Trivy on images; Gitleaks on app repos |
| Deployment audit | GitHub Actions run history + CloudTrail for AWS API calls via OIDC roles |

---

## Cost considerations

Chargeable resources and idle cleanup are documented in [cost-and-cleanup.md](./cost-and-cleanup.md). Version 1 avoids NAT Gateways and managed Kubernetes to keep baseline cost predictable.

---

## Future enhancements

| Enhancement | Rationale |
|-------------|-----------|
| RDS | Stateful workloads; requires backup and network isolation design |
| Lambda | Event-driven and API fragments without persistent EC2 |
| ECS / EKS | Container orchestration at scale; replaces single-host Docker |
| Private subnets + VPC endpoints | Stronger network isolation without public instance IPs |
| Application Load Balancer | Multiple instances and TLS termination |
| Multi-region | DR and latency; duplicates state and pipeline complexity |
| DynamoDB state locking | Alternative if S3 lockfile constraints appear in org policy |

---

## Developer-to-platform interaction

```mermaid
sequenceDiagram
  participant Dev as Application developer
  participant AppRepo as platform-demo-fastapi-app
  participant GH as GitHub Actions
  participant PlatWF as Reusable workflow (Repo 1)
  participant AWS as AWS (ECR, SSM, EC2)
  participant PlatTeam as Platform team

  Dev->>AppRepo: Push code / open PR
  AppRepo->>GH: App CI (tests, Gitleaks, build, Trivy)
  GH->>PlatWF: workflow_call on success
  PlatWF->>AWS: OIDC → push image, SSM deploy dev
  AWS-->>PlatWF: Health check result
  Dev->>GH: Request prod promotion (approval)
  PlatWF->>AWS: SSM deploy prod (same digest)

  PlatTeam->>PlatRepo: Terraform PR (infra changes)
  Note over PlatRepo,AWS: Infrastructure pipeline only in Repo 1
```

---

## Repository structure (planned)

Phase 0 does not mandate final folder layout; Phase 1 implementation is expected to align with:

```
multi-env-aws-delivery-platform/
├── docs/                    # Architecture and runbooks (this phase)
├── terraform/
│   ├── modules/
│   └── environments/
│       ├── dev/
│       └── prod/
├── .github/workflows/       # Infrastructure + reusable app workflows
└── scripts/                 # SSM deployment, health, rollback
```

The current repository contains foundational `.gitignore` and `README.md`; expanding `README.md` with links to `docs/` is recommended in Phase 1.

---

## Assumptions and open decisions

See final project report for a consolidated list. Key items:

- ECR layout: one repository per app vs per environment prefix.
- Whether development EC2 is stopped on a schedule when idle.
- Bootstrap of the S3 state bucket (manual vs one-time Terraform bootstrap).
- Exact GitHub environments and protection rules for production approvals.

---

## Related documents

- [Pipeline design](./pipeline-design.md)
- [IAM design](./iam-design.md)
- [Cost and cleanup](./cost-and-cleanup.md)
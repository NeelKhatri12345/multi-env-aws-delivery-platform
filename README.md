# Multi-Environment AWS Delivery Platform

A Terraform-managed AWS platform that provisions **Development** and **Production** as separate compute environments within a single shared VPC (not separate VPCs), and supports automated, SSM-based container deployment with digest-verified production promotion and tested rollback.

This repository owns the **infrastructure**: networking, compute, IAM, container registry, state management, monitoring, and the SSM deployment documents that applications are deployed through. The sample application and its CI/CD pipeline live in a separate repository (see [Repository responsibilities](#repository-responsibilities-and-two-repository-model)).

---

## Key capabilities

| Capability | Status |
|---|---|
| Shared VPC with per-environment public subnets | Implemented |
| Separate Development and Production EC2 hosts | Implemented |
| Docker runtime via instance user data | Implemented |
| Encrypted gp3 root volumes, IMDSv2 enforced | Implemented |
| No SSH — management via AWS Systems Manager only | Implemented |
| Shared, immutable-tag ECR repository with scan-on-push | Implemented |
| S3 remote state with native locking, per-environment state files | Implemented |
| Environment-specific IAM instance profiles | Implemented |
| GitHub OIDC authentication (no long-lived AWS credentials) | Implemented |
| SSM-based deployment with health-check and rollback | Implemented |
| Digest-verified manual production promotion | Implemented |
| CloudWatch EC2 alarms and reserved application log groups | Implemented |
| Infrastructure CI/CD workflows in this repository | **Not implemented** (placeholder files only) |
| Automated Terraform drift detection | **Future enhancement** |
| Application log shipping to CloudWatch | **Not implemented** (log groups exist; no agent configured) |
| High availability, auto scaling, load balancing, NAT Gateway, private subnets | **Not implemented** — out of scope for this version |

---

## Architecture overview

Full architecture, diagrams, and design rationale: [`docs/architecture.md`](docs/architecture.md).

At a high level:

- One **VPC** with public subnets for Development and Production (no NAT Gateway; outbound access via an Internet Gateway).
- One **Development EC2 instance** and one **Production EC2 instance**, each running Docker and managed exclusively through **AWS Systems Manager**.
- One **shared ECR repository** that both environments pull the same image digest from.
- **Separate Terraform state** per environment, backed by a single versioned, encrypted S3 bucket with native S3 lock files.
- **CloudWatch** alarms per instance (CPU, status check) and a reserved application log group per environment.

---

## Repository responsibilities and two-repository model

| Repository | Owns |
|---|---|
| **This repository** (`multi-env-aws-delivery-platform`) | Terraform modules and environment roots, SSM deployment documents, IAM roles/policies, infrastructure documentation |
| [`platform-demo`](https://github.com/NeelKhatri12345/platform-demo) | FastAPI application source, tests, Dockerfile, and its own GitHub Actions CI/CD workflows |

The two repositories are independent. The application repository does **not** call a reusable workflow hosted in this repository — it runs its own self-contained workflows that authenticate to AWS via OIDC and invoke the SSM deployment documents defined here directly.

---

## AWS services and their roles

| Service | Role in this platform |
|---|---|
| **VPC / Subnets / Internet Gateway** | Network isolation; public subnets per environment; no NAT Gateway |
| **EC2** | One Docker host per environment (Development, Production) |
| **IAM** | Per-environment EC2 instance roles (SSM + scoped ECR pull); a dedicated OIDC role for GitHub Actions |
| **ECR** | Single shared repository for application images, immutable tags, scan on push |
| **Systems Manager (SSM)** | Instance management (no SSH) and the Command documents that perform container deployment, health-checking, and rollback |
| **S3** | Terraform remote state backend (versioned, encrypted, public access blocked, native lock files) |
| **CloudWatch** | Per-environment EC2 metric alarms (CPU, status check) and a reserved application log group |
| **STS / OIDC** | Federated, short-lived credentials for GitHub Actions — no stored AWS access keys |

---

## Terraform structure and state management

```
terraform/
├── bootstrap/                 # One-time: creates the S3 state bucket
├── modules/
│   ├── networking/             # VPC, subnets, IGW, routing
│   ├── compute/                 # EC2 instance + security group
│   ├── iam/                      # EC2 instance role/profile, scoped ECR pull policy
│   ├── ecr/                       # Shared container repository
│   ├── cloudwatch/                 # EC2 alarms + application log group
│   └── github-actions-oidc/         # IAM role trusted by GitHub's OIDC provider
└── environments/
    ├── dev/                    # Development root: shared networking + shared ECR + GitHub OIDC role + Development IAM/compute/monitoring/SSM document
    └── prod/                  # Production root: Production IAM/compute/monitoring/SSM document; consumes shared networking, ECR and GitHub role info from the Development root's remote state
```

- **State backend:** a single S3 bucket, created once via `terraform/bootstrap/`.
- **State isolation:** `env/dev/terraform.tfstate` and `env/prod/terraform.tfstate` — separate keys, separate `terraform plan`/`apply` cycles.
- **Locking:** native S3 lock files (no DynamoDB table).
- **Cross-environment reuse:** the Development root owns the shared VPC, shared ECR repository, and the GitHub Actions OIDC role, alongside its own Development IAM, compute, monitoring, and SSM resources. The Production root owns only its own Production IAM, compute, monitoring, and SSM resources, and reads the shared networking, shared ECR repository, and relevant GitHub Actions role information from the Development root's state via `terraform_remote_state`, so networking, the registry, and the OIDC role are never duplicated. Development does not manage Production's EC2 IAM role, and Production does not manage Development's EC2 IAM role — each root owns its own environment's IAM role.

---

## CI/CD and application deployment workflow

Infrastructure and reusable-deploy automation in **this** repository is **not yet implemented**. All four files under `.github/workflows/` are currently **empty placeholders** (zero bytes) and **none is operational**:

| Placeholder workflow | Intended future purpose |
|---|---|
| `terraform-plan.yml` | Future Terraform plan automation |
| `terraform-apply.yml` | Future Terraform apply automation |
| `terraform-drift.yml` | Future Terraform drift detection |
| `reusable-deploy-ec2.yml` | Future reusable application deployment workflow (`workflow_call`) |

Application delivery runs entirely from the [`platform-demo`](https://github.com/NeelKhatri12345/platform-demo) repository's own workflows:

| Stage | Where |
|---|---|
| Python unit tests | `platform-demo` CI workflow |
| Docker build and local health-check smoke test | `platform-demo` CI workflow |
| Image tagging | Full Git commit SHA (40-character hex) |
| AWS authentication | GitHub OIDC → short-lived credentials assuming an IAM role in this account; no stored AWS keys |
| Image publish | Push to the shared ECR repository |
| Development deployment | Automatic, triggered on push to `main`, via an `aws ssm send-command` call against a Development deployment document |
| Production promotion | **Separate, manually triggered** workflow — not automatic |

No Gitleaks, Trivy, or Checkov scanning is currently wired into the active application workflow.

---

## Development-to-Production promotion

Production is never built from source directly. Promotion:

1. An operator manually triggers the production workflow, supplying the **image tag** (Git commit SHA) and the **expected ECR digest** for that tag.
2. The workflow calls `ecr:BatchGetImage` and compares the **actual image digest** in ECR for the supplied tag against the **operator-provided expected digest**.
3. If the digests do not match, the workflow fails and does **not** deploy.
4. Only on a digest match does the workflow send the deployment command to the Production instance.

This verifies that Production receives exactly the image artifact the operator intended to promote — never a rebuild. It supports promoting the same image artifact that was validated in Development, but the workflow itself does **not** independently verify Development's deployment history; that assurance depends on the operator supplying the correct tag and digest for an image that was actually deployed and validated in Development.

---

## Health checks and rollback

Both environments use an SSM Command document (defined in this repository) that:

- Pulls the new image **before** touching the running container.
- Replaces the running container only after the pull succeeds.
- Polls an HTTP health endpoint after starting the new container.
- On health-check failure, **restores and re-verifies the previous container** rather than leaving the environment broken, and exits with a failure status.
- Only removes the previous container after the new one is confirmed healthy.

**Rollback has been deliberately tested in Development**, using a disposable, intentionally unhealthy image to trigger the failure path — the SSM document correctly detected the failed health check and restored the prior working container. Rollback has **not** been exercised in Production.

---

## Security architecture

| Control | Implementation |
|---|---|
| No long-lived AWS credentials | GitHub Actions authenticates via OIDC to a dedicated IAM role |
| No inbound SSH | Security groups have no SSH ingress rule; all instance access is via SSM |
| Least-privilege EC2 role | Each environment's instance role is scoped to SSM core permissions plus pull-only access to the shared ECR repository |
| Encrypted storage | EC2 root volumes are encrypted gp3 |
| Instance metadata hardening | IMDSv2 is required on both instances |
| Encrypted, access-controlled state | The S3 state bucket is versioned, encrypted, and blocks public access |
| Immutable image tags | The shared ECR repository rejects tag overwrites |

---

## Monitoring and observability

- **CloudWatch metric alarms** exist per environment for EC2 CPU utilization and instance status checks.
- **CloudWatch Log Groups** are reserved per environment for future application logs.
- **Application log shipping is not yet configured** — no CloudWatch Agent or log-forwarding mechanism is currently deployed to the instances. The log groups exist as a destination only.

---

## Deployment and operational documentation links

| Document | Covers |
|---|---|
| [`docs/architecture.md`](docs/architecture.md) | Platform architecture, diagrams, environment design |
| [`docs/pipeline-design.md`](docs/pipeline-design.md) | Pipeline stage design and responsibilities |
| [`docs/iam-design.md`](docs/iam-design.md) | IAM roles, OIDC trust design, least-privilege model |
| [`docs/cost-and-cleanup.md`](docs/cost-and-cleanup.md) | Cost drivers and teardown guidance |

---

## Cost considerations

- Running costs are driven primarily by the two EC2 instances (Development, Production) and their EBS volumes.
- There is no NAT Gateway, load balancer, or managed database in this version, which keeps the baseline footprint low.
- ECR storage and CloudWatch alarm/log-group costs are minor relative to compute.
- See [`docs/cost-and-cleanup.md`](docs/cost-and-cleanup.md) for a fuller breakdown and idle-resource guidance.

---

## Future enhancements

The following are **not implemented** and are called out explicitly so they are not mistaken for current behavior:

- Operational content in this repository’s four `.github/workflows/` placeholders (`terraform-plan.yml`, `terraform-apply.yml`, `terraform-drift.yml`, and `reusable-deploy-ec2.yml`).
- Terraform CI/CD and automated drift detection in this repository.
- A working reusable application deployment workflow hosted here.
- Gitleaks, Trivy, and Checkov scanning integrated into the active pipelines.
- CloudWatch Agent-based application log shipping.
- High availability, auto scaling, load balancing, private subnets, NAT Gateway, or a managed database.
- Production rollback testing (currently validated in Development only).

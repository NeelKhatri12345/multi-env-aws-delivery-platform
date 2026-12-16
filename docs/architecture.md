# Multi-Environment AWS Delivery Platform — Architecture

As-built architecture for the Terraform-managed AWS delivery platform: a single-account, single-region design that provisions Development and Production compute inside one shared VPC, and delivers a containerized FastAPI application through GitHub Actions, Amazon ECR, and AWS Systems Manager.

This document describes what is **implemented today**. Items that are planned but not built are listed under [Future enhancements](#10-future-enhancements) and must not be treated as current behavior.

Related documents: [pipeline-design.md](./pipeline-design.md) · [iam-design.md](./iam-design.md) · [cost-and-cleanup.md](./cost-and-cleanup.md)

---

## 1. Architecture overview

### Purpose

The platform provides:

- Reproducible AWS infrastructure for Development and Production via Terraform.
- SSH-free instance management and container deployment via AWS Systems Manager.
- Automated Development deployment and digest-checked, manually triggered Production promotion for a sample FastAPI application.

### Two-repository model

| Repository | Responsibility |
|---|---|
| **`multi-env-aws-delivery-platform`** (this repo) | Terraform roots and modules, SSM Command documents, IAM (including GitHub OIDC role and environment-scoped policies), CloudWatch foundations, and infrastructure documentation |
| **[`platform-demo`](https://github.com/NeelKhatri12345/platform-demo)** | FastAPI application, tests, Dockerfile, and the active GitHub Actions workflows that build, publish, deploy to Development, and promote to Production |

The application repository does **not** call a reusable workflow from this repository. Its workflows are self-contained: they authenticate to AWS with OIDC and invoke the SSM documents defined here.

Infrastructure GitHub Actions workflows in this repository (under `.github/workflows/`) are **empty placeholders** and are not operational. Deployment scripts under `scripts/deployment/` are likewise empty placeholders; the live deployment logic lives inside the Terraform-managed SSM documents.

### Account and region

| Dimension | As built |
|---|---|
| AWS accounts | Single account |
| Region | Single region (`ap-south-1`) |
| Network | One shared VPC; Development and Production are separate compute environments (separate public subnets and EC2 instances), not separate VPCs |

### Implemented vs not implemented

| Area | Status |
|---|---|
| Shared VPC, public subnets, IGW, public routing | Implemented |
| Development and Production EC2 + Docker | Implemented |
| Environment-specific EC2 IAM roles/instance profiles | Implemented |
| Shared ECR (immutable tags, scan on push) | Implemented |
| S3 remote state with native lock files | Implemented |
| GitHub Actions OIDC role + scoped policies | Implemented |
| SSM deployment documents with health check and rollback | Implemented |
| CloudWatch EC2 alarms + reserved application log groups | Implemented |
| Application CI/CD in `platform-demo` (tests, build, ECR push, SSM deploy) | Implemented |
| Manual Production promotion with digest verification | Implemented |
| Infrastructure CI/CD in this repository | **Not implemented** (empty workflow placeholders) |
| Reusable application workflow hosted here | **Not implemented** |
| Automated Terraform drift detection | **Not implemented** |
| Gitleaks / Trivy / Checkov in active pipelines | **Not implemented** |
| CloudWatch Agent / application log shipping | **Not implemented** |
| NAT Gateway, private subnets, load balancers, HA, auto scaling | **Not implemented** |

---

## 2. High-level architecture diagram

```mermaid
flowchart TB
  TF["Terraform operator / workstation\nlocal plan and apply only"]

  subgraph github["GitHub"]
    GH["GitHub Actions\nplatform-demo application workflows"]
  end

  subgraph aws["AWS account — single region"]
    STS["AWS STS\nAssumeRoleWithWebIdentity"]
    GHROLE["GitHub Actions IAM role\npermissions attached to this role"]
    ECR["Shared ECR repository\nimmutable tags · scan on push"]
    S3["S3 Terraform remote state\nversioned · encrypted · native S3 lock files"]
    SSM["AWS Systems Manager\nSendCommand + deploy documents"]

    subgraph cw["CloudWatch"]
      ALARMS["Metric alarms\nCPUUtilization · StatusCheckFailed"]
      LOGS["Reserved application log groups\nno CloudWatch Agent / no log ingestion configured"]
    end

    DEVROLE["Development EC2 instance profile\nSSM core + scoped ECR pull"]
    PRODROLE["Production EC2 instance profile\nSSM core + scoped ECR pull"]

    subgraph vpc["Shared VPC"]
      IGW["Internet Gateway"]
      RT["Public route table\nassociated with both public subnets\ndefault route 0.0.0.0/0 → IGW"]

      subgraph devnet["Development public subnet — AZ A"]
        DEVASSOC["Route-table association"]
        DEV["Development EC2 + Docker\napp bound to 127.0.0.1:8000\nSG: egress only · no inbound · no SSH"]
      end

      subgraph prodnet["Production public subnet — AZ B"]
        PRODASSOC["Route-table association"]
        PROD["Production EC2 + Docker\napp bound to 127.0.0.1:8000\nSG: egress only · no inbound · no SSH"]
      end
    end
  end

  TF -->|"state read/write + lock"| S3

  GH --> STS
  STS -->|"issues temporary credentials for"| GHROLE
  GHROLE -->|"ECR image publish"| ECR
  GHROLE -->|"ssm:SendCommand"| SSM
  SSM --> DEV
  SSM --> PROD

  DEVROLE --> DEV
  PRODROLE --> PROD
  DEV -->|"ecr pull via instance role"| ECR
  PROD -->|"ecr pull via instance role"| ECR

  DEV -->|"standard EC2 metrics"| ALARMS
  PROD -->|"standard EC2 metrics"| ALARMS

  RT --> IGW
  RT -.-> DEVASSOC
  RT -.-> PRODASSOC
```

**Network and exposure notes (verified against Terraform and the SSM documents):**

- Development and Production share **one VPC**. They use **separate public subnets in different Availability Zones** and **separate EC2 instances**.
- There is **no NAT Gateway**. Outbound traffic uses the Internet Gateway via the public route table.
- Instance security groups define **egress only**. There are **no inbound rules**, including **no SSH**.
- The application container is bound to **loopback on the host** (`127.0.0.1:8000:8000`). Health checks run locally on the instance (`http://127.0.0.1:8000/health`). The application is **not** published as an internet-facing service through a security-group ingress rule or load balancer.
- Instances receive a public IPv4 for outbound connectivity and SSM agent reachability; that does not imply public application exposure.

---

## 3. Infrastructure components

### VPC, subnets, and routing

Owned by the **Development Terraform root** (shared networking module).

| Resource | Behavior |
|---|---|
| VPC | Single VPC (default CIDR `10.0.0.0/16`) with DNS hostnames and DNS support enabled |
| Public subnets | Two public subnets in the first two available AZs (defaults `10.0.1.0/24` Development, `10.0.2.0/24` Production); `map_public_ip_on_launch` enabled |
| Internet Gateway | Attached to the VPC |
| Route table | One public route table with `0.0.0.0/0 → IGW`, associated to both public subnets |
| Private subnets / NAT / VPC endpoints | Not provisioned |

### EC2 compute

| Environment | Placement | Notable settings |
|---|---|---|
| Development | Public subnet index 0 | Encrypted gp3 root volume; IMDSv2 required (`http_tokens = required`); detailed monitoring off |
| Production | Public subnet index 1 (from Development remote state) | Same compute module defaults; creation is gated by `enable_compute` (default `true`) |

Each environment has its own security group with **no ingress rules** and unrestricted egress for SSM, ECR, and package repositories.

### Docker runtime

Instance `user_data` (Amazon Linux 2023) installs and starts Docker and ensures the Amazon SSM Agent is enabled and running. It does **not** pull or start the application image — that is performed later by the SSM deployment document.

### IAM and instance profiles

| Principal | Owner | Purpose |
|---|---|---|
| Development EC2 instance role + profile | Development root | `AmazonSSMManagedInstanceCore` + pull-only ECR permissions scoped to the shared repository |
| Production EC2 instance role + profile | Production root | Same pattern, Production-scoped naming |
| GitHub Actions OIDC role | Development root | Trust policy for the `platform-demo` repository subject via an existing GitHub OIDC provider (provider is referenced, not created by this stack) |

GitHub Actions permissions (ECR push; Development/Production `ssm:SendCommand` scoped to the relevant document and instance) are attached as inline role policies. Production’s SendCommand policy is created only when Production compute is enabled, and attaches to the shared GitHub Actions role name exported from Development remote state.

### Amazon ECR

One **shared** repository owned by the Development root:

- Image tag mutability: **IMMUTABLE**
- Scan on push: enabled
- Encryption: AES256
- Lifecycle policy: expires **untagged** images after a retention window; tagged images are not auto-expired (so the same digest can be promoted)

### AWS Systems Manager

- Instances are managed without SSH (SSM Agent + instance profile).
- Deployment is performed by environment-specific SSM **Command** documents that accept a 40-character hex `ImageTag`, pull from ECR, replace the container, health-check, and roll back on failure.
- Document names (as defined in Terraform): Development `meadp-deploy-platform-demo`; Production `meadp-deploy-platform-demo-prod`.

### S3 remote state and locking

- A one-time **bootstrap** root creates the state bucket (versioning, SSE-S3 AES256, full public-access block, BucketOwnerEnforced, TLS-only bucket policy, `prevent_destroy`).
- Environment backends use separate object keys (`env/dev/terraform.tfstate`, `env/prod/terraform.tfstate`) with `encrypt = true` and **`use_lockfile = true`** (native S3 locking; no DynamoDB lock table).

### CloudWatch monitoring

Per environment (when compute exists):

- Metric alarm: EC2 `CPUUtilization` above threshold (default 80%), 2 × 300s average, `treat_missing_data = notBreaching`
- Metric alarm: EC2 `StatusCheckFailed` ≥ 1, 2 × 300s maximum, `treat_missing_data = notBreaching`
- Log group reserved for application logs (default retention 7 days)

CloudWatch Agent installation and application log shipping are **not** configured. The log groups are destinations only.

---

## 4. Terraform architecture

```
terraform/
├── bootstrap/                 # One-time S3 state bucket
├── modules/
│   ├── networking/
│   ├── compute/
│   ├── iam/
│   ├── ecr/
│   ├── cloudwatch/
│   └── github-actions-oidc/
└── environments/
    ├── dev/                   # Shared networking/ECR/OIDC + Development resources
    └── prod/                  # Production resources; reads shared outputs from Dev state
```

### Roots and ownership

| Root | Owns | Consumes |
|---|---|---|
| **`terraform/bootstrap/`** | S3 state bucket and its hardening | — |
| **`terraform/environments/dev/`** | Shared VPC/subnets/IGW/routing; shared ECR; GitHub Actions OIDC role; Development IAM/compute/CloudWatch; Development SSM deploy document; GitHub ECR-push and Development SSM policies | — |
| **`terraform/environments/prod/`** | Production IAM/compute/CloudWatch (compute gated by `enable_compute`); Production SSM deploy document; Production-scoped GitHub SSM policy | VPC, Production subnet, ECR details, and GitHub Actions role name from Development remote state |

Development does **not** manage the Production EC2 IAM role. Production does **not** manage shared networking, ECR, or the GitHub OIDC role.

### State and locking

| Concern | Implementation |
|---|---|
| Backend | S3 |
| Dev state key | `env/dev/terraform.tfstate` |
| Prod state key | `env/prod/terraform.tfstate` |
| Locking | Native S3 lock files (`use_lockfile = true`) |
| Cross-root sharing | Production `terraform_remote_state` against the Development state |

Terraform modules under `terraform/modules/` are reusable building blocks; environment roots compose them and hold environment-specific documents and IAM policies.

---

## 5. Application delivery architecture

Application delivery is implemented entirely in the **`platform-demo`** repository. Production promotion is a **separate manually triggered workflow** — not an automatic stage of the CI workflow.

```mermaid
flowchart TD
  A["Push or pull request to main\nin platform-demo"] --> B["Python unit tests"]
  B --> C["Docker build"]
  C --> D["Docker smoke test\nlocal /health check"]

  D -->|pull request only| E["Stop after CI"]
  D -->|push to main| F["GitHub Actions assumes\nAWS role via OIDC"]

  F --> G["Push image to ECR\ntagged with full commit SHA"]
  G --> H["Automatic Development deploy\nSSM SendCommand"]
  H --> I["Poll SSM invocation\nand verify health via deploy document"]

  J["Manual workflow_dispatch\nPromote to Production"] --> K["Validate image tag\nand expected digest inputs"]
  K --> L["Compare operator-provided\nexpected digest to actual ECR digest"]
  L -->|mismatch| M["Fail — no deploy"]
  L -->|match| N["SSM SendCommand\nto Production document"]
  N --> O["Poll SSM invocation\nand verify health via deploy document"]
```

### Lifecycle details (verified against `platform-demo` workflows)

| Stage | Trigger | Behavior |
|---|---|---|
| Test + Docker smoke | Push or PR to `main` | Install dependencies, run `pytest`, build image, run container, poll `/health` |
| Publish to ECR | Push to `main` only | OIDC → assume AWS role → build/push image tagged with the full Git commit SHA |
| Deploy Development | Push to `main` only (after publish) | `ssm:SendCommand` against the Development deploy document; workflow polls invocation status |
| Promote Production | **Manual** `workflow_dispatch` only | Operator supplies image tag + expected `sha256:…` digest; workflow verifies ECR digest, then deploys only on match |

The promotion workflow verifies that the **operator-provided expected digest** matches the **actual ECR digest** for the supplied tag. It supports promoting the same artifact validated in Development, but it does **not** independently inspect Development deployment history.

No Gitleaks, Trivy, or Checkov steps are present in the active application workflows.

---

## 6. Deployment and rollback mechanism

Both environments use the same operational pattern, encoded in their respective SSM Command documents.

### Deploy sequence

1. **Reconcile** interrupted prior state (current/previous container name combinations) using existence, running state, and HTTP health checks before mutating further.
2. **Authenticate to ECR** and **`docker pull`** the target image **before** replacing the running container.
3. If a current container exists, rename it to a previous name and stop it.
4. Start the new container (`--restart unless-stopped`, loopback publish `127.0.0.1:8000:8000`, `APP_VERSION` set to the image tag).
5. Poll `http://127.0.0.1:8000/health` (fixed attempt/sleep budget).
6. On success, remove the previous container.
7. On failure after replacement has started, remove the failed candidate, restore the previous container name, restart it, re-run the health check, and exit non-zero.

### Rollback testing status

| Environment | Rollback path exercised |
|---|---|
| Development | Deliberately tested with a disposable unhealthy image; previous healthy container was restored |
| Production | Rollback path exists in the document, but **has not been tested** |

---

## 7. Security boundaries

| Control | As built |
|---|---|
| GitHub → AWS auth | OIDC (`AssumeRoleWithWebIdentity`); short-lived credentials; no long-lived access keys in repositories |
| IAM least privilege | EC2 roles: SSM core + ECR pull scoped to the shared repo ARN; GitHub role: ECR push to that repo + SendCommand scoped to deploy document and target instance |
| Remote access | SSM only; no SSH keys; security groups have **no inbound rules** |
| Instance metadata | IMDSv2 required |
| Disk encryption | EC2 root volumes encrypted (gp3) |
| State protection | S3 versioning, SSE-S3, public access blocked, TLS-only policy, native lock files |
| Image integrity | Immutable ECR tags; Production promotion compares expected vs actual digest before deploy |

---

## 8. Monitoring and observability

| Signal | Status |
|---|---|
| EC2 CPU utilization alarm | Configured per environment with compute |
| EC2 status-check failed alarm | Configured per environment with compute |
| Application log groups | Created per environment (destination reserved) |
| CloudWatch Agent / log shipping | **Not configured** — application logs are not shipped to CloudWatch today |
| SSM command output | Available through SSM invocation results used by GitHub Actions waiters |

---

## 9. Design decisions and trade-offs

| Decision | Rationale | Trade-off |
|---|---|---|
| EC2 + Docker instead of ECS/EKS | Keeps Version 1 small, inspectable, and low-cost while still exercising real deploy/rollback mechanics | No orchestrator features (service discovery, rolling multi-task updates, managed scheduling) |
| Shared VPC with environment-specific public subnets | Clear environment separation without duplicating networking or paying for a second VPC | Blast-radius sharing at the VPC layer; subnet/IAM/instance isolation must be maintained carefully |
| No NAT Gateway | Avoids a major idle cost driver while still allowing ECR pulls and SSM connectivity via public subnets + IGW | Instances have public IPs; stronger isolation would need private subnets + endpoints later |
| SSM instead of SSH | Removes inbound management ports and key distribution; fits IAM-audited operations | Operators must use SSM Session Manager / Run Command rather than classic SSH workflows |
| One shared ECR repo with immutable tags | Same artifact moves Development → Production by tag/digest; no rebuild on promote | Repository access policies must remain carefully scoped |
| Operator-supplied digest verification on promote | Prevents deploying a different artifact than intended if a tag were ever wrong or confused | Relies on the operator providing the correct expected digest; does not auto-query Development deploy history |

---

## 10. Future enhancements

The following are **not implemented** and are called out so they are not mistaken for current architecture:

- Automated Terraform drift detection (scheduled or post-merge non-empty plan checks).
- Working Terraform CI/CD workflows in this repository (`fmt` / `validate` / `plan` / `apply` automation).
- CloudWatch Agent installation and application log shipping into the reserved log groups.
- Private subnets and VPC endpoints (stronger network isolation without public instance addressing).
- Load balancing, multi-instance high availability, and auto scaling.
- Container orchestration with ECS or EKS.
- Integrating Gitleaks, Trivy, and Checkov into active pipelines.
- Deliberate Production rollback validation (currently proven in Development only).

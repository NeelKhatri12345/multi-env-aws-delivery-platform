# Pipeline Design — Infrastructure and Application Delivery

As-built description of how infrastructure changes and application releases are delivered for the Multi-Environment AWS Delivery Platform.

Related documents: [architecture.md](./architecture.md) · [iam-design.md](./iam-design.md)

---

## Summary

| Pipeline | Where it lives | Status |
|---|---|---|
| Infrastructure (Terraform) | This repository (`.github/workflows/`) | **Not implemented** — four empty placeholder workflow files |
| Application (build, test, publish, deploy) | [`platform-demo`](https://github.com/NeelKhatri12345/platform-demo) | **Implemented** — self-contained workflows |

There is **no** reusable `workflow_call` deploy workflow hosted in this repository. Application workflows do not call into this repo.

Gitleaks, Trivy, and Checkov are **not** wired into any active workflow. Automated Terraform drift detection is **not** implemented.

---

## Design principles (as practiced)

| Principle | As built |
|---|---|
| Separation of concerns | Infrastructure Terraform is operated from this repository (currently manually). Application CI/CD runs only in `platform-demo`. |
| Least privilege | One GitHub Actions IAM role for `platform-demo`, with scoped ECR push and environment-scoped `ssm:SendCommand` policies. Separate EC2 instance profiles for Development and Production. |
| Promotion safety | Production promotion is manual and verifies an operator-supplied expected ECR digest against the actual digest for the image tag. |
| No long-lived AWS keys | Application workflows authenticate with GitHub OIDC → `AssumeRoleWithWebIdentity`. |

---

## Infrastructure pipeline (this repository)

### Status

| Workflow file | Content |
|---|---|
| `.github/workflows/terraform-plan.yml` | Empty placeholder (0 bytes) |
| `.github/workflows/terraform-apply.yml` | Empty placeholder (0 bytes) |
| `.github/workflows/terraform-drift.yml` | Empty placeholder (0 bytes) |
| `.github/workflows/reusable-deploy-ec2.yml` | Empty placeholder (0 bytes) |

Terraform plan/apply for bootstrap, Development, and Production roots is performed by an **operator workstation**, not by GitHub Actions in this repository.

### Intended future behavior (not implemented)

When implemented, infrastructure CI would typically cover `terraform fmt` / `validate` / `plan` on pull requests and gated `apply` for Development/Production, plus optional drift detection. That remains a [future enhancement](./architecture.md#10-future-enhancements).

---

## Application pipeline (`platform-demo`)

### Workflows

| Workflow | Trigger | Purpose |
|---|---|---|
| `ci.yml` | Push / PR to `main` | Python tests, Docker build, Docker smoke test; on push to `main` only: OIDC → ECR publish → automatic Development SSM deploy |
| `promote-prod.yml` | Manual `workflow_dispatch` | Validate tag + expected digest; verify against ECR; deploy Production via SSM only on match |
| `aws-oidc-test.yml` | Manual `workflow_dispatch` | Connectivity check that OIDC can assume the GitHub Actions role |
| `build-rollback-test-image.yml` | Manual `workflow_dispatch` | Builds/pushes a disposable unhealthy image used to exercise Development rollback |

### CI and Development deploy (`ci.yml`)

```mermaid
flowchart TD
  A["Push or PR to main"] --> B["Python tests pytest"]
  B --> C["Docker build"]
  C --> D["Docker smoke test /health"]
  D -->|pull request| E["Stop — no publish or deploy"]
  D -->|push to main| F["OIDC AssumeRoleWithWebIdentity"]
  F --> G["Push image to ECR\ntag = full commit SHA"]
  G --> H["SSM SendCommand\nDevelopment deploy document"]
  H --> I["Poll GetCommandInvocation\nuntil Success or failure"]
```

Key behaviors:

- Images are tagged with the **full 40-character Git commit SHA**.
- Development deployment is **automatic** after a successful publish on `main`.
- Deployment uses `aws ssm send-command` against the Development SSM document; the workflow polls the invocation result.
- Health verification for the container is performed **inside** the SSM document (loopback `http://127.0.0.1:8000/health`), not by opening inbound security-group rules to the internet.

### Production promotion (`promote-prod.yml`)

Production is **not** an automatic stage of `ci.yml`.

```mermaid
flowchart TD
  A["Manual workflow_dispatch\nimage_tag + expected_digest"] --> B["Validate input formats"]
  B --> C["OIDC AssumeRoleWithWebIdentity"]
  C --> D["ECR BatchGetImage\nactual digest for tag"]
  D --> E{"actual == expected?"}
  E -->|no| F["Fail — no deploy"]
  E -->|yes| G["SSM SendCommand\nProduction deploy document"]
  G --> H["Poll GetCommandInvocation"]
```

The workflow verifies the **operator-provided expected digest** against the **actual ECR digest** for the supplied tag. It supports promoting the same artifact validated in Development, but does **not** independently inspect Development deployment history.

### Security scanning

| Tool | In active workflows? |
|---|---|
| Gitleaks | No |
| Trivy | No |
| Checkov | No |
| ECR scan on push | Yes (repository setting; not a GitHub Actions step) |

---

## Deployment runtime contract (SSM)

Live deployment logic is in Terraform-managed SSM Command documents (`meadp-deploy-platform-demo` and `meadp-deploy-platform-demo-prod`), not in `scripts/deployment/*.sh` (those files are empty placeholders).

Both documents:

1. Pull the image before replacing the running container.
2. Start the new container bound to `127.0.0.1:8000:8000`.
3. Poll the local health endpoint.
4. Restore the previous container on failure; remove the previous container only after the new one is healthy.

Rollback was deliberately tested in **Development** only. Production rollback has **not** been tested.

---

## Repository hosting matrix

| Concern | `multi-env-aws-delivery-platform` | `platform-demo` |
|---|---|---|
| Terraform modules and env roots | Yes | No |
| SSM deploy documents | Yes | No |
| Active application CI/CD | No | Yes |
| Reusable deploy workflow for apps | No (placeholder only) | N/A — self-contained |
| Infrastructure Terraform CI | No (placeholders) | No |

---

## Future enhancements

- Implement Terraform plan/apply workflows and optional drift detection in this repository.
- Add Gitleaks, Trivy, and/or Checkov to active pipelines if desired.
- Optionally extract a reusable deploy workflow once infrastructure CI exists.

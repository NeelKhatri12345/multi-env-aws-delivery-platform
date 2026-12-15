# Multi-Environment AWS Delivery Platform

Terraform-driven AWS infrastructure provisioning and application delivery across development and production environments.

**Phase 0 — architecture and planning (documentation only).** Infrastructure code and workflows are introduced in later phases.

## Documentation

| Document | Description |
|----------|-------------|
| [docs/architecture.md](docs/architecture.md) | Platform overview, AWS architecture, pipelines summary, diagrams |
| [docs/pipeline-design.md](docs/pipeline-design.md) | Infrastructure vs application pipeline stages and triggers |
| [docs/iam-design.md](docs/iam-design.md) | IAM roles, OIDC trust, least-privilege model |
| [docs/cost-and-cleanup.md](docs/cost-and-cleanup.md) | Cost drivers, idle strategies, teardown levels |

## Repositories

- **This repository:** platform Terraform, CI/CD, scripts, and docs.
- **Future:** `platform-demo-fastapi-app` — sample FastAPI consumer of reusable deployment workflows.
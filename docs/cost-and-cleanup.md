# Cost and Cleanup Strategy

## Purpose

This document lists **potentially chargeable AWS resources** for Version 1 of the Multi-Environment AWS Delivery Platform, identifies what can be **stopped or destroyed when idle**, and outlines an **infrastructure cleanup strategy** suitable for development sandboxes and demo environments.

Version 1 deliberately excludes **NAT Gateways**, **RDS**, **ECS/EKS**, and **Application Load Balancers** to keep recurring costs lower and operations simpler.

---

## Cost philosophy

| Principle | Rationale |
|-----------|-----------|
| Pay for running compute | EC2 is the primary variable cost driver |
| Avoid idle networking charges | No NAT Gateway in v1 |
| Right-size dev | Smaller instance types and optional stop schedules in dev |
| Retain state and images selectively | S3 state and ECR images have storage cost but enable fast restore |
| Document teardown | Prevent orphaned resources after experiments |

---

## Potentially chargeable AWS resources (Version 1)

| Resource | Billing model | Typical cost driver |
|----------|---------------|---------------------|
| EC2 (development) | Per second when **running** | Instance type, hours online, attached EBS |
| EC2 (production) | Per second when **running** | Uptime SLA; larger instance if required |
| EBS volumes | Per GB-month | Size and type (gp3); attached to EC2 |
| Elastic IP | Free when associated to running instance; charge if **unassociated** | Orphaned EIPs after teardown |
| VPC, subnets, IGW, security groups | No direct hourly charge | Data processing via IGW (egress) |
| ECR | Storage per GB-month; data transfer | Number and size of images; lifecycle policies |
| S3 (Terraform state) | Storage + requests | State file size; plan/apply frequency |
| S3 data transfer | Egress beyond free tier | Rare for small state files |
| CloudWatch Logs | Ingestion and storage | Log verbosity and retention |
| CloudWatch Metrics / alarms | Custom metrics and alarms | Number of alarms |
| Systems Manager | Standard API usage for Run Command | Usually low at demo scale |
| Data transfer | Out to internet | Docker pulls, image pushes, app traffic |

**Not in Version 1 (no charge from this project):** NAT Gateway, ALB, RDS, Lambda (unless added later), EKS control plane.

---

## Resources that can be reduced when idle

| Resource | Idle strategy | Production note |
|----------|---------------|-----------------|
| Development EC2 | **Stop** instance on schedule (nights/weekends) or manual stop after demos | N/A |
| Production EC2 | Do not stop for availability unless maintenance window | Use maintenance process |
| ECR images | Lifecycle policy: keep last N images or delete untagged | Retain prod-approved digests per policy |
| CloudWatch Logs | Short retention in dev (e.g. 7–14 days); longer in prod per compliance | Adjust in Terraform Phase 1 |
| Elastic IPs | Release if instance terminated and EIP not reused | Avoid orphaned EIPs |

Stopping a dev EC2 instance **halts compute charges** for that instance; **EBS storage still bills**.

---

## Development vs production cost posture

| Area | Development | Production |
|------|-------------|------------|
| Instance size | Smaller (e.g. burstable) | Sized for workload + headroom |
| Uptime | Intermittent acceptable | Continuous |
| Log retention | Shorter | Longer |
| ECR retention | Aggressive prune | Conservative prune |
| Approvals | Auto deploy | Manual approval for deploy and infra apply |

---

## Infrastructure cleanup strategy

### Levels of teardown

```mermaid
flowchart TD
  L0[Level 0: Stop dev EC2] --> L1[Level 1: Destroy dev Terraform workspace]
  L1 --> L2[Level 2: Destroy all env workspaces]
  L2 --> L3[Level 3: Remove state bucket and ECR repos]
  L3 --> L4[Level 4: Account cleanup / OIDC provider removal]
```

| Level | Action | State / data | When to use |
|-------|--------|--------------|-------------|
| **0 — Pause** | Stop dev EC2; keep ECR and state | Preserved | End of workday, cost saving |
| **1 — Dev teardown** | `terraform destroy` dev workspace only | Prod untouched | Refresh dev sandbox |
| **2 — Full env teardown** | Destroy dev + prod workspaces | State keys empty or removed | End of pilot project |
| **3 — Shared resources** | Delete ECR repos (after images exported if needed), empty S3 state bucket | Irreversible without backup | Account decommission |
| **4 — Account hygiene** | Remove OIDC provider, CI roles, CloudWatch log groups | Full reset | Leave no platform footprint |

Always run destroy from the **infrastructure pipeline** or approved operator workstation with the **infra OIDC role**, never from application pipelines.

### Order of destruction (recommended)

1. Confirm no production dependency; export image digests if required.
2. Destroy **production** workspace first if removing all environments (avoid dev-only orphans referencing prod-only IAM).
3. Destroy **development** workspace.
4. Remove ECR repositories after images are no longer needed.
5. Empty and delete S3 state bucket **only** after confirming no Terraform backend still references it.
6. Release unassociated Elastic IPs and verify no ENIs remain.

### Application-level cleanup

- Remove containers on EC2 via SSM script (stop/remove Docker containers) before instance destroy.
- Clear local Docker images on instance optional; instance termination removes ephemeral disk unless on dedicated volume.

---

## Preventing cost surprises

| Risk | Mitigation |
|------|------------|
| Forgotten dev instance running | Tags (`Owner`, `Environment`, `AutoStop`); optional EventBridge + Lambda stop schedule in future |
| Orphaned EIPs | Terraform `destroy` + post-destroy audit script |
| ECR storage growth | Lifecycle policy: expire untagged images after N days |
| CloudWatch log growth | Retention days set in Terraform; avoid debug flood in prod |
| Failed applies leaving partial resources | Terraform state tracks partial creates; re-plan and destroy stuck resources |

---

## Monitoring cost (optional extensions)

Not required for Version 1 implementation but recommended for operations:

| Tool | Use |
|------|-----|
| AWS Cost Explorer | Filter by tag `Project=multi-env-aws-delivery-platform` |
| AWS Budgets | Alert on monthly threshold |
| Instance tags | Mandatory for chargeback |

Tagging strategy should be defined in Phase 1 Terraform modules (`Environment`, `Project`, `ManagedBy=terraform`).

---

## GitHub Actions cost note

GitHub Actions minutes are billed per organization plan; self-hosted runners are out of scope for Version 1. Infrastructure and application pipelines are separate to avoid unnecessary duplicate job minutes.

---

## Summary checklist before long idle periods

- [ ] Stop development EC2 (or destroy dev workspace if not needed for weeks).
- [ ] Verify no open PR plans holding state locks (resolve stale S3 lock files per runbook).
- [ ] Confirm ECR lifecycle rules are active.
- [ ] Confirm CloudWatch log retention is set in dev.
- [ ] Document last known good image digest for demo app.

---

## Related documents

- [Architecture overview](./architecture.md)
- [Pipeline design](./pipeline-design.md)
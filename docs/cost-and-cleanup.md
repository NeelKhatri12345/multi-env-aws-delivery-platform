# Cost and Cleanup Strategy

Practical cost drivers and safe idle/teardown guidance for the Multi-Environment AWS Delivery Platform as built.

Related documents: [architecture.md](./architecture.md) · [pipeline-design.md](./pipeline-design.md)

---

## Cost philosophy

| Principle | Rationale |
|---|---|
| Compute is the main variable cost | Development and Production EC2 instances dominate when running |
| Avoid idle networking charges | No NAT Gateway, load balancer, or managed Kubernetes control plane |
| Stopping ≠ free | Stopping EC2 stops instance-hours; **attached EBS volumes still bill** |
| Prefer pause over destroy for demos | Destroying Terraform-managed resources is not routine cleanup |
| State and images are cheap but real | S3 state and ECR storage persist after compute stops |

This document does **not** publish currency estimates; AWS pricing varies by region and time. Use Cost Explorer with project tags for actual spend.

---

## Potentially chargeable resources (as built)

| Resource | Billing model | Notes for this platform |
|---|---|---|
| EC2 Development / Production | Per second while **running** | Default instance type is cost-conscious (`t3.small`) |
| EBS root volumes (gp3, encrypted) | Per GB-month | Continues while instances are stopped |
| Public IPv4 on instances | Address-related charges may apply when associated | Architecture uses public subnets; no Elastic IP resources are defined in Terraform |
| VPC, subnets, IGW, route tables, security groups | No direct hourly charge | Egress via IGW may incur data transfer |
| ECR | Storage + data transfer | Lifecycle expires **untagged** images; tagged images retained |
| S3 Terraform state | Storage + requests | Versioned; lock files are small |
| CloudWatch metric alarms | Per alarm | CPU and status-check alarms per environment with compute |
| CloudWatch log groups | Storage / ingestion if used | Groups exist, but **no CloudWatch Agent / application log shipping** is configured, so ingestion from the app is not expected today |
| Systems Manager Run Command | API usage | Typically low at this scale |

**Not provisioned (no charge from this project):** NAT Gateway, Application Load Balancer, RDS, ECS/EKS control plane, VPC endpoints.

---

## Idle strategies

| Resource | Safe idle action | Caution |
|---|---|---|
| Development EC2 | Stop the instance when not demoing | EBS still bills; public IP may change on start |
| Production EC2 | Prefer leave running for availability; stop only for planned maintenance | Same EBS note |
| ECR | Rely on untagged-image lifecycle expiry | Do not delete tagged digests still needed for promotion/rollback demos |
| CloudWatch log groups | Short retention already (default 7 days) | No agent shipping today |
| Terraform state bucket | Keep | Do not delete as “cleanup”; it holds authoritative state |

**Do not** treat `terraform destroy` as a daily cost-saving step. Destroy is for sandbox teardown or project end, after reviewing dependencies (Production remote-state reads Development outputs).

---

## Development vs production posture

| Area | Development | Production |
|---|---|---|
| Instance size | Cost-conscious | Same module defaults today (`t3.small`) |
| Uptime | Intermittent stop acceptable | Continuous preferred |
| Deploy path | Automatic on `main` | Manual digest-verified promotion |
| Log retention | 7 days (default) | 7 days (default) |

---

## Cleanup levels (non-routine)

Destroying Terraform-managed resources is **not** routine idle cleanup. Use pause (stop Development EC2) for day-to-day cost control. The sequence below applies only when deliberately retiring the platform.

### Constraints that drive teardown order

| Fact | Implication |
|---|---|
| Production state reads shared outputs from Development remote state | Destroy **Production** before **Development** |
| The shared ECR repository is owned by the Development root | Image cleanup must happen **while the repository still exists** |
| ECR `force_delete` is `false` | Destroying Development fails (or is blocked) if the repository still contains images |
| Lifecycle policy retains **tagged** images | Tagged images are not auto-expired; operators must remove unneeded images deliberately |
| Bootstrap state is stored **in** the S3 backend bucket it created | Migrate bootstrap state off that bucket **before** deleting the bucket |

### Final platform retirement sequence

```mermaid
flowchart TD
  L0["Level 0: Stop Development EC2 if only pausing"] --> L1["1. Destroy Production Terraform root"]
  L1 --> L2["2. Remove unneeded ECR images\nwhile the repository still exists"]
  L2 --> L3["3. Destroy Development Terraform root\nshared networking ECR OIDC"]
  L3 --> L4["4. Migrate bootstrap state\noff the S3 backend bucket"]
  L4 --> L5["5. Remove object versions and delete markers\nthen delete the S3 state bucket"]
```

| Step | Action | Why |
|---|---|---|
| **0 — Pause (optional)** | Stop Development EC2 | Day-to-day idle savings; not full teardown |
| **1 — Production root** | Destroy the Production Terraform root first | Production depends on Development remote-state outputs; removing Development first would strand Production state |
| **2 — ECR images** | Remove images that are no longer needed **while the ECR repository still exists**. Preserve required tags/digests until they are no longer needed | The repository is managed by Development with `force_delete = false`, and tagged images are retained by lifecycle policy. Images must be cleared **before** Development destroy or repository deletion will fail |
| **3 — Development root** | Destroy the Development Terraform root (shared networking, ECR, GitHub OIDC role, and Development resources) | Only after Production is gone and unneeded images have been removed |
| **4 — Bootstrap state migration** | Migrate the bootstrap root’s own state from its S3 backend to a **local backend** or another **independent** backend | Bootstrap state lives inside the same S3 bucket. Deleting the bucket while that backend still points at it can strand or corrupt bootstrap state management |
| **5 — State bucket removal** | Only after **all** Terraform backends have been migrated or retired: securely remove S3 object versions and delete markers, then delete the bucket | Final hygiene; never delete the bucket to “clear” a lock or as casual cleanup |

Always operate Terraform from an **approved workstation** with reviewed plans. Application pipelines must **not** destroy infrastructure (they have no Terraform state permissions).

Do **not** treat the steps above as a checklist for routine cost saving, and do not script destructive commands into day-to-day operations.

### Application-level cleanup before instance destroy

- Prefer draining containers via the SSM deploy path or an intentional SSM shell session before destroying compute.
- Instance termination removes instance store; root EBS is deleted on termination as configured (`delete_on_termination = true`).

---

## Preventing cost surprises

| Risk | Mitigation |
|---|---|
| Forgotten Development instance running | Stop when idle; tag resources with `Project` / `Environment` / `ManagedBy` |
| ECR storage growth | Untagged lifecycle policy already in place |
| Assuming stopped instance is free | Remember EBS (and any address charges) continue |
| Accidental shared-resource destroy | Destroy Production first; clear unneeded ECR images before Development destroy (`force_delete = false`); migrate bootstrap state before deleting the state bucket |
| Stale state locks | Resolve lock files deliberately; do not delete the state bucket to “clear” a lock |

---

## Optional operational extensions (not required)

| Tool | Use |
|---|---|
| AWS Cost Explorer | Filter by `Project=multi-env-aws-delivery-platform` tags |
| AWS Budgets | Alert on monthly threshold |
| Scheduled Development stop/start | Future automation; not implemented |

---

## Checklist before a long idle period

- [ ] Stop Development EC2 if demos are paused (accept EBS still bills).
- [ ] Confirm no abandoned Terraform operations hold lock files unexpectedly.
- [ ] Confirm ECR lifecycle rules remain active for untagged images.
- [ ] Record the last known-good image tag/digest used for demos.
- [ ] Do **not** destroy shared networking/ECR/state as routine idle cleanup.

---

## Related documents

- [Architecture overview](./architecture.md)
- [Pipeline design](./pipeline-design.md)

# CloudWatch module

EC2 **standard** metric alarms and a reserved application **log group**.

| Resource | Behavior |
|---|---|
| CPU alarm | `CPUUtilization` average above threshold (default 80%), 2 × 300s |
| Status-check alarm | `StatusCheckFailed` ≥ 1, 2 × 300s |
| Missing data | `treat_missing_data = notBreaching` (suitable when an instance is stopped) |
| Log group | Created with configurable retention (default 7 days) |

## Explicit non-goals

- No SNS actions, dashboards, or custom metrics.
- **No CloudWatch Agent** and **no application log shipping** — the log group is a destination placeholder only.
- Do not document EC2 → CloudWatch log ingestion as implemented.

Reuse from Development unconditionally and from Production when compute exists (`enable_compute = true`).

## Note

The empty `modules/monitoring/` directory is an unused leftover placeholder. This `cloudwatch` module is the active monitoring module.

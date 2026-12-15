# CloudWatch module

EC2 **standard** metric alarms (CPU, status check) and an application **log group** placeholder.

- `treat_missing_data = notBreaching` suits stopped dev instances.
- No SNS actions, dashboards, or custom metrics.
- Log group retention defaults to **7 days**; shipping logs requires CloudWatch Agent (later).

Reuse in production when a production EC2 instance exists (`module.compute` with `enable_compute = true`).
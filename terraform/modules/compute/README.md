# Compute module

Docker-ready EC2 host for this platform.

| Setting | As built |
|---|---|
| AMI | Latest Amazon Linux 2023 from SSM public parameter (default) |
| Security group | **No inbound rules**; egress open for SSM, ECR, and updates |
| Root volume | Encrypted **gp3**, delete on termination |
| Metadata | **IMDSv2 required** (`http_tokens = required`) |
| Public IP | Optional association for outbound access without NAT |
| Monitoring | Detailed monitoring off (standard metrics only) |

Pass `user_data` from the environment root to install Docker and ensure the SSM Agent is running. Application image pull/start is **not** done in user data — SSM deploy documents own that lifecycle.

Reuse for Production with a different subnet, instance profile, and `name_prefix`.

## Outputs

`instance_id`, `instance_private_ip`, `instance_public_ip`, `security_group_id`, `ami_id`

## Notes

- `lifecycle.ignore_changes` on `associate_public_ip_address` avoids forced replacement when AWS reports `false` while an instance is stopped.
- This is the active compute module. The empty `modules/compute_ec2/` directory is an unused leftover placeholder.

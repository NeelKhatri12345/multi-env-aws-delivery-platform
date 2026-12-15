# Compute module

Docker-ready EC2 host: security group (no SSH), encrypted gp3 root volume, IMDSv2 required, optional public IP for outbound access without NAT.

Pass `user_data` to install Docker and ensure SSM Agent is running. Reuse for production with a different subnet, profile, and prefix.

## Outputs

`instance_id`, `instance_private_ip`, `instance_public_ip`, `security_group_id`, `ami_id`
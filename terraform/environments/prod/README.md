# Production environment (Terraform root)

Separate state at `env/prod/terraform.tfstate`. Shared VPC, production subnet (index 1), and ECR are read from the **development** remote state—nothing duplicated here.

## Managed in this root

- Production EC2 IAM role and instance profile (`meadp-prod-ec2-ssm`)
- Production EC2 + security group (optional: `enable_compute = true`)

## Before apply

Ensure development state outputs exist (`terraform apply` in `terraform/environments/dev`).

## Launch production EC2

Set `enable_compute = true` in a `.tfvars` file or CLI when ready. Until then, only IAM is provisioned.

## CloudWatch

Add `module.cloudwatch` after production EC2 exists, passing `module.compute[0].instance_id` and a production log group name (for example `/meadp/production/application`). Do not create prod alarms before compute is enabled.
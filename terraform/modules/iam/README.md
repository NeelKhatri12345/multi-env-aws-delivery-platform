# IAM module — EC2 SSM instance profile

Creates an EC2 IAM role with `ec2.amazonaws.com` trust, attaches **AmazonSSMManagedInstanceCore**, and publishes an instance profile for SSM access without SSH.

Reuse per environment by setting `name_prefix` (for example `meadp-dev` or `meadp-prod`) so each environment gets a distinct role and profile.

## Outputs

`ec2_role_name`, `ec2_role_arn`, `ec2_instance_profile_name`, `ec2_instance_profile_arn`
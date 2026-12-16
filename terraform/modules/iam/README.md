# IAM module — EC2 SSM instance profile

Creates an EC2 IAM role trusted by `ec2.amazonaws.com`, attaches **AmazonSSMManagedInstanceCore**, optionally attaches a **scoped ECR pull** inline policy, and publishes an instance profile for SSM access without SSH.

Reuse per environment by setting `name_prefix` (for example Development vs Production) so each environment gets a **distinct** role and profile.

## Behavior

| Feature | Detail |
|---|---|
| Trust | EC2 service principal only |
| SSM | AWS managed `AmazonSSMManagedInstanceCore` |
| ECR pull | Created when `ecr_repository_arns` is non-empty: `GetAuthorizationToken` on `*`; pull actions scoped to the provided repository ARNs |
| SSH keys | Not required; security groups are defined in the compute module |

## Outputs

`ec2_role_name`, `ec2_role_arn`, `ec2_instance_profile_name`, `ec2_instance_profile_arn`

## Notes

- This module does **not** create the GitHub Actions OIDC role (see `github-actions-oidc`).
- CloudWatch Agent permissions are **not** included; application log shipping is not configured on the platform.

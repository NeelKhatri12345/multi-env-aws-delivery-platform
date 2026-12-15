# GitHub Actions OIDC module

Reads an **existing** `aws_iam_openid_connect_provider` and creates an IAM role with **AssumeRoleWithWebIdentity** trust for a fixed GitHub OIDC `sub` and `aud`.

This phase creates **trust only**—no ECR, EC2, SSM, or managed policy attachments.

## Outputs

`role_name`, `role_arn`, `oidc_provider_arn`
# GitHub Actions OIDC module

Reads an **existing** `aws_iam_openid_connect_provider` and creates an IAM role whose trust policy allows `sts:AssumeRoleWithWebIdentity` for a fixed GitHub OIDC `aud` and `sub` (`StringEquals`, exact match).

## Scope of this module

| Included | Not included |
|---|---|
| Data source for existing OIDC provider | Creating the OIDC provider |
| IAM role + trust policy | ECR, SSM, or other permission policies |

Service permissions (ECR push, `ssm:SendCommand`, `GetCommandInvocation`) are attached as **inline policies on the environment roots** (Development / Production), not inside this module.

## Outputs

`role_name`, `role_arn`, `oidc_provider_arn`

## Notes

- The OIDC provider does not grant AWS permissions by itself; callers receive temporary credentials for this role after STS validates trust conditions.
- Infrastructure Terraform CI roles are **not** provided by this module and are not implemented elsewhere in the repository today.

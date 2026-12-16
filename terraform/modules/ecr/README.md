# ECR module

Creates one **shared** Amazon ECR repository for application images promoted by tag/digest across Development and Production.

## Defaults

| Setting | Default |
|---|---|
| Tag mutability | `IMMUTABLE` |
| Scan on push | Enabled |
| Encryption | AES256 |
| Lifecycle | Expire **untagged** images after 30 days; tagged images retained |
| Force delete | `false` |

## Inputs

`repository_name`, optional mutability/scan/lifecycle settings, `tags`.

## Outputs

`repository_name`, `repository_arn`, `repository_url`, `registry_id`

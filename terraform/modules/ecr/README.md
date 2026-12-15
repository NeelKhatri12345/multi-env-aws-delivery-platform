# ECR module

Creates one **shared** Amazon ECR repository for container images promoted by digest across development and production.

Defaults: **IMMUTABLE** tags, scan on push, **AES256** encryption, lifecycle rule expiring **untagged** images after 30 days (tagged images retained).

## Inputs

`repository_name`, optional mutability/scan settings, `tags`.

## Outputs

`repository_name`, `repository_arn`, `repository_url`, `registry_id`
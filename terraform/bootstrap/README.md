# Terraform bootstrap — S3 remote state bucket

One-time bootstrap stack that provisions the Amazon S3 bucket used for Terraform remote state across this platform.

## Purpose

Terraform state holds resource identifiers and metadata for plan/apply. A shared, durable S3 backend supports collaborative and CI/CD use without relying on a single laptop’s local state.

Separate object keys isolate stacks in the same bucket, for example:

| Stack | State key |
|---|---|
| Bootstrap | `bootstrap/terraform.tfstate` |
| Development | `env/dev/terraform.tfstate` |
| Production | `env/prod/terraform.tfstate` |

## Backend status

This root’s `versions.tf` already configures the **S3 backend** with:

- `encrypt = true`
- `use_lockfile = true` (native S3 locking — **no DynamoDB lock table**)
- region `ap-south-1`

The first apply historically used local state until the bucket existed; state has since been migrated to S3. New operators should `terraform init` against the configured remote backend (do not invent a second bucket).

## Bucket hardening (as built)

| Control | Setting |
|---|---|
| Naming | Prefix + random hex suffix for global uniqueness |
| Versioning | Enabled |
| Encryption | SSE-S3 (AES256) |
| Public access | All public-access block settings enabled |
| Ownership | `BucketOwnerEnforced` (ACLs cannot grant public access) |
| Transport | Bucket policy denies `s3:*` when `aws:SecureTransport` is false |
| Deletion safety | `force_destroy = false` and `lifecycle.prevent_destroy` on the bucket |

## Resources

| Resource | Purpose |
|---|---|
| `random_id` | Unique suffix for bucket name |
| `aws_s3_bucket` | State bucket |
| `aws_s3_bucket_versioning` | Versioning enabled |
| `aws_s3_bucket_server_side_encryption_configuration` | SSE-S3 AES256 |
| `aws_s3_bucket_public_access_block` | Block all public access |
| `aws_s3_bucket_ownership_controls` | BucketOwnerEnforced |
| `aws_s3_bucket_policy` | Deny non-TLS access |

## Validation

From this directory (operator workstation):

```powershell
terraform fmt -recursive
terraform init
terraform validate
```

Review `terraform plan` before any apply. Do not destroy this bucket while Development or Production backends still reference it.

## Authentication

Uses the AWS CLI credential chain (profile or environment variables). Do not commit credentials to this repository.

Infrastructure GitHub Actions workflows in this repository are **not** implemented; bootstrap is not applied by those empty workflow placeholders.

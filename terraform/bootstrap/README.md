# Terraform bootstrap — S3 remote state bucket

This directory contains a **one-time bootstrap** stack that provisions the Amazon S3 bucket used to store Terraform remote state for the Multi-Environment AWS Delivery Platform.

## Why this S3 bucket is needed

Terraform state holds resource identifiers and metadata required for planning and applying infrastructure changes. Storing state in S3 (instead of only on individual machines) gives the team a **shared, durable backend** for CI/CD and collaborative workflows. Development, production, and this bootstrap stack will use **separate state keys** in the same bucket (for example `env/dev/terraform.tfstate`, `env/prod/terraform.tfstate`, and `bootstrap/terraform.tfstate`).

## Why we initially use local state

The S3 bucket **does not exist until this configuration is applied**. Terraform cannot use an S3 backend for this stack on the first run because there is nowhere to store state yet. This bootstrap therefore uses Terraform’s **default local backend** (`terraform.tfstate` in this directory) until the bucket is created.

After a successful `terraform apply`, you will **migrate** this stack’s state into the new bucket (see below). Environment stacks will be configured to use the S3 backend from their first remote-backed run.

## Why the bucket name uses a random suffix

S3 bucket names must be **globally unique** across all AWS accounts. A fixed name such as `meadp-tfstate` is likely already taken. This configuration uses a **descriptive prefix** (`bucket_name_prefix`, default `meadp-tfstate`) plus a **random hex suffix** from `random_id` so the name is unique without hardcoding a guess that might collide.

## Versioning

**S3 versioning is enabled** on the state bucket so previous versions of state objects are retained. That supports recovery if a state file is accidentally overwritten and aligns with safe Terraform operations. This bootstrap does **not** add lifecycle rules that expire old versions, so historical state versions are not automatically deleted.

## Public access

**All public access block settings are enabled**, and object ownership is **BucketOwnerEnforced**, so ACLs cannot grant public read access. Terraform state often contains sensitive metadata; the bucket must not be publicly readable.

## Encryption

**Server-side encryption with SSE-S3 (AES256)** is enabled on the bucket. That encrypts state at rest without introducing customer-managed KMS keys in this initial implementation.

## Insecure transport

A **bucket policy denies `s3:*` when `aws:SecureTransport` is false**, requiring TLS for access to the bucket and its objects.

## Native state locking (later)

Environment Terraform configurations will use the S3 backend with **native lock files** (`use_lockfile = true` in the `backend "s3"` block), supported in Terraform 1.5+. That avoids a separate DynamoDB table for locking. Locking will be configured when adding backend blocks to the dev/prod (and migrated bootstrap) configurations—not in this initial bootstrap, which remains on local state until migration.

## Migrating bootstrap state to S3

After reviewing and applying this stack:

1. Note the bucket name from `terraform output state_bucket_name`.
2. Add an `backend "s3"` block to this directory (in a follow-up change), for example:
   - `bucket` — output value from step 1
   - `key` — `bootstrap/terraform.tfstate`
   - `region` — `ap-south-1`
   - `use_lockfile` — `true`
   - `encrypt` — `true`
3. Run `terraform init -migrate-state` and confirm migration of local state to S3.
4. Remove or archive the local `terraform.tfstate` backup only after verifying state in S3.

Do **not** add the S3 backend block until the bucket exists and you are ready to migrate.

## Resources

| Resource | Purpose |
|----------|---------|
| `random_id` | Unique suffix for bucket name |
| `aws_s3_bucket` | State bucket (`force_destroy = false`, `prevent_destroy`) |
| `aws_s3_bucket_versioning` | Versioning enabled |
| `aws_s3_bucket_server_side_encryption_configuration` | SSE-S3 AES256 |
| `aws_s3_bucket_public_access_block` | Block all public access |
| `aws_s3_bucket_ownership_controls` | BucketOwnerEnforced |
| `aws_s3_bucket_policy` | Deny non-TLS access |

## Validation (local)

From this directory:

```powershell
terraform fmt -recursive
terraform init
terraform validate
```

Do not run `terraform apply` until you have reviewed the plan.

## Authentication

Uses the **AWS CLI credential chain** (for example `aws configure` profile or environment variables). Do not commit credentials or secrets to this repository.
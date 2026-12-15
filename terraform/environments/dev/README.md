# Development environment (Terraform root)

This root currently provisions the **shared Version 1 network foundation** (one VPC, two public subnets) for the platform. State is stored at `env/dev/terraform.tfstate` in the bootstrap S3 bucket.

Subnet index `0` is tagged for development compute; index `1` for production compute, per architecture (shared VPC, environment segregation at subnet level).

Future compute modules will attach to these subnets. Run `terraform init` before plan/apply.
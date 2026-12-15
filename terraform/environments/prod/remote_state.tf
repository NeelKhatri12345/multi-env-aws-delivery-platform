data "terraform_remote_state" "dev" {
  backend = "s3"

  config = {
    bucket       = var.dev_state_bucket
    key          = var.dev_state_key
    region       = var.aws_region
    use_lockfile = true
  }
}

locals {
  vpc_id               = data.terraform_remote_state.dev.outputs.vpc_id
  vpc_cidr_block       = data.terraform_remote_state.dev.outputs.vpc_cidr_block
  production_subnet_id = data.terraform_remote_state.dev.outputs.public_subnet_ids[1]

  ecr_repository_name = data.terraform_remote_state.dev.outputs.ecr_repository_name
  ecr_repository_arn  = data.terraform_remote_state.dev.outputs.ecr_repository_arn
  ecr_repository_url  = data.terraform_remote_state.dev.outputs.ecr_repository_url
  ecr_registry_id     = data.terraform_remote_state.dev.outputs.ecr_registry_id
}
data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  # First two AZs in the region; subnets map to distinct AZs for resilience.
  availability_zones = slice(data.aws_availability_zones.available.names, 0, 2)
}

module "networking" {
  source = "../../modules/networking"

  name_prefix         = var.name_prefix
  vpc_cidr            = var.vpc_cidr
  availability_zones  = local.availability_zones
  public_subnet_cidrs = var.public_subnet_cidrs

  public_subnet_name_prefixes = [var.name_prefix, "meadp-prod"]

  public_subnet_tags = {
    "0" = {
      Role        = "development-compute"
      Environment = "development"
    }
    "1" = {
      Role        = "production-compute"
      Environment = "production"
    }
  }

  tags = {
    Environment = "shared"
    Component   = "networking"
  }
}

module "ecr" {
  source = "../../modules/ecr"

  repository_name = var.ecr_repository_name

  tags = {
    Component   = "ecr"
    Environment = "shared"
  }
}

module "iam" {
  source = "../../modules/iam"

  name_prefix         = var.name_prefix
  ecr_repository_arns = [module.ecr.repository_arn]

  tags = {
    Component = "iam"
  }
}

module "compute" {
  source = "../../modules/compute"

  name_prefix                 = var.name_prefix
  vpc_id                      = module.networking.vpc_id
  subnet_id                   = module.networking.public_subnet_ids[0]
  root_volume_size            = var.ec2_root_volume_size
  instance_type               = var.ec2_instance_type
  instance_profile_name       = module.iam.ec2_instance_profile_name
  associate_public_ip_address = true

  user_data = file("${path.module}/user_data.sh")

  tags = {
    Component = "compute"
  }
}

module "cloudwatch" {
  source = "../../modules/cloudwatch"

  name_prefix                = var.name_prefix
  ec2_instance_id            = module.compute.instance_id
  application_log_group_name = var.application_log_group_name
  log_retention_in_days      = var.cloudwatch_log_retention_in_days

  tags = {
    Component = "monitoring"
  }
}

module "github_actions_oidc" {
  source = "../../modules/github-actions-oidc"

  oidc_provider_arn   = var.github_oidc_provider_arn
  role_name           = var.github_actions_role_name
  github_oidc_subject = var.github_oidc_subject

  tags = {
    Component = "iam"
    Purpose   = "github-actions-oidc"
  }
}
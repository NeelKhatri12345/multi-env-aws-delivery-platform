module "iam" {
  source = "../../modules/iam"

  name_prefix         = var.name_prefix
  ecr_repository_arns = [local.ecr_repository_arn]

  tags = {
    Component   = "iam"
    Environment = "production"
  }
}

# Production EC2 is intentionally gated. Set enable_compute = true when ready to launch.
module "compute" {
  count  = var.enable_compute ? 1 : 0
  source = "../../modules/compute"

  name_prefix                 = var.name_prefix
  vpc_id                      = local.vpc_id
  subnet_id                   = local.production_subnet_id
  instance_profile_name       = module.iam.ec2_instance_profile_name
  instance_type               = var.ec2_instance_type
  root_volume_size            = var.ec2_root_volume_size
  associate_public_ip_address = true

  user_data = file("${path.module}/user_data.sh")

  tags = {
    Component   = "compute"
    Environment = "production"
  }
}
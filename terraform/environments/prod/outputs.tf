output "vpc_id" {
  description = "Shared VPC ID (from development state)."
  value       = local.vpc_id
}

output "vpc_cidr_block" {
  description = "Shared VPC CIDR (from development state)."
  value       = local.vpc_cidr_block
}

output "production_subnet_id" {
  description = "Production public subnet ID (index 1 from development state)."
  value       = local.production_subnet_id
}

output "ecr_repository_name" {
  description = "Shared ECR repository name (from development state)."
  value       = local.ecr_repository_name
}

output "ecr_repository_arn" {
  description = "Shared ECR repository ARN (from development state)."
  value       = local.ecr_repository_arn
}

output "ecr_repository_url" {
  description = "Shared ECR repository URL (from development state)."
  value       = local.ecr_repository_url
}

output "ecr_registry_id" {
  description = "ECR registry ID (from development state)."
  value       = local.ecr_registry_id
}

output "ec2_iam_role_name" {
  description = "Production EC2 IAM role name (SSM + ECR pull)."
  value       = module.iam.ec2_role_name
}

output "ec2_iam_role_arn" {
  description = "Production EC2 IAM role ARN."
  value       = module.iam.ec2_role_arn
}

output "ec2_instance_profile_name" {
  description = "Production EC2 instance profile name."
  value       = module.iam.ec2_instance_profile_name
}

output "prod_ec2_instance_id" {
  description = "Production EC2 instance ID (empty until enable_compute is true)."
  value       = var.enable_compute ? module.compute[0].instance_id : null
}

output "prod_ec2_security_group_id" {
  description = "Production EC2 security group ID (empty until enable_compute is true)."
  value       = var.enable_compute ? module.compute[0].security_group_id : null
}
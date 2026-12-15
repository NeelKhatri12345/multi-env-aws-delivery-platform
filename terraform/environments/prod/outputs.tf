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

output "prod_cloudwatch_cpu_alarm_name" {
  description = "Production EC2 high CPU CloudWatch alarm name (null until enable_compute is true)."
  value       = var.enable_compute ? module.cloudwatch[0].cpu_alarm_name : null
}

output "prod_cloudwatch_status_check_alarm_name" {
  description = "Production EC2 status check CloudWatch alarm name (null until enable_compute is true)."
  value       = var.enable_compute ? module.cloudwatch[0].status_check_alarm_name : null
}

output "prod_application_log_group_name" {
  description = "Production application CloudWatch Log Group name (null until enable_compute is true)."
  value       = var.enable_compute ? module.cloudwatch[0].application_log_group_name : null
}

output "prod_ssm_deploy_document_name" {
  description = "Production SSM deployment document name (always created)."
  value       = aws_ssm_document.deploy_platform_demo_prod.name
}

output "prod_ssm_deploy_document_arn" {
  description = "Production SSM deployment document ARN (always created)."
  value       = aws_ssm_document.deploy_platform_demo_prod.arn
}

output "github_actions_ssm_deploy_prod_policy_name" {
  description = "Name of the production-scoped GitHub Actions SendCommand policy (null until enable_compute is true)."
  value       = var.enable_compute ? aws_iam_role_policy.github_actions_ssm_deploy_prod[0].name : null
}
output "vpc_id" {
  description = "Platform VPC ID."
  value       = module.networking.vpc_id
}

output "vpc_cidr_block" {
  description = "Platform VPC CIDR."
  value       = module.networking.vpc_cidr_block
}

output "public_subnet_ids" {
  description = "Public subnet IDs (index 0: development, index 1: production)."
  value       = module.networking.public_subnet_ids
}

output "public_subnet_availability_zones" {
  description = "AZ for each public subnet."
  value       = module.networking.public_subnet_availability_zones
}

output "internet_gateway_id" {
  description = "Internet gateway ID."
  value       = module.networking.internet_gateway_id
}

output "public_route_table_id" {
  description = "Shared public route table ID."
  value       = module.networking.public_route_table_id
}

output "ec2_iam_role_name" {
  description = "Development EC2 IAM role name (SSM)."
  value       = module.iam.ec2_role_name
}

output "ec2_iam_role_arn" {
  description = "Development EC2 IAM role ARN."
  value       = module.iam.ec2_role_arn
}

output "ec2_instance_profile_name" {
  description = "Development EC2 instance profile name for SSM."
  value       = module.iam.ec2_instance_profile_name
}

output "ecr_repository_name" {
  description = "Shared ECR repository name."
  value       = module.ecr.repository_name
}

output "ecr_repository_arn" {
  description = "Shared ECR repository ARN."
  value       = module.ecr.repository_arn
}

output "ecr_repository_url" {
  description = "Shared ECR repository URL."
  value       = module.ecr.repository_url
}

output "ecr_registry_id" {
  description = "AWS account ID for the ECR registry."
  value       = module.ecr.registry_id
}

output "dev_ec2_instance_id" {
  description = "Development EC2 instance ID."
  value       = module.compute.instance_id
}

output "dev_ec2_private_ip" {
  description = "Development EC2 private IP."
  value       = module.compute.instance_private_ip
}

output "dev_ec2_public_ip" {
  description = "Development EC2 public IP."
  value       = module.compute.instance_public_ip
}

output "dev_ec2_security_group_id" {
  description = "Development EC2 security group ID."
  value       = module.compute.security_group_id
}

output "cloudwatch_cpu_alarm_name" {
  description = "Development EC2 high CPU CloudWatch alarm name."
  value       = module.cloudwatch.cpu_alarm_name
}

output "cloudwatch_status_check_alarm_name" {
  description = "Development EC2 status check CloudWatch alarm name."
  value       = module.cloudwatch.status_check_alarm_name
}

output "cloudwatch_application_log_group_name" {
  description = "CloudWatch Log Group reserved for future application logs."
  value       = module.cloudwatch.application_log_group_name
}

output "github_actions_role_name" {
  description = "IAM role name for platform-demo GitHub Actions OIDC."
  value       = module.github_actions_oidc.role_name
}

output "github_actions_role_arn" {
  description = "IAM role ARN for platform-demo GitHub Actions OIDC."
  value       = module.github_actions_oidc.role_arn
}
variable "aws_region" {
  description = "AWS region for the development environment."
  type        = string
  default     = "ap-south-1"
}

variable "name_prefix" {
  description = "Resource naming prefix for this environment."
  type        = string
  default     = "meadp-dev"
}

variable "vpc_cidr" {
  description = "VPC CIDR block (shared platform network for v1)."
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs; index 0 intended for development compute, index 1 for production compute."
  type        = list(string)
  default     = ["10.0.1.0/24", "10.0.2.0/24"]
}

variable "ec2_instance_type" {
  description = "Development EC2 instance type (cost-conscious default)."
  type        = string
  default     = "t3.small"
}

variable "ec2_root_volume_size" {
  description = "Development EC2 root volume size (GiB)."
  type        = number
  default     = 30
}

variable "ecr_repository_name" {
  description = "Shared ECR repository name for application images (same digest promoted dev to prod)."
  type        = string
  default     = "meadp/platform-demo-fastapi-app"
}

variable "github_oidc_provider_arn" {
  description = "Existing GitHub Actions OIDC provider ARN."
  type        = string
  default     = "arn:aws:iam::476646938431:oidc-provider/token.actions.githubusercontent.com"
}

variable "github_actions_role_name" {
  description = "IAM role for platform-demo GitHub Actions OIDC."
  type        = string
  default     = "meadp-github-actions-platform-demo"
}

variable "github_oidc_subject" {
  description = "Immutable OIDC subject for platform-demo main branch."
  type        = string
  default     = "repo:NeelKhatri12345@167405386/platform-demo@1497451669:ref:refs/heads/main"
}

variable "application_log_group_name" {
  description = "CloudWatch Log Group for future application logs (destination only)."
  type        = string
  default     = "/meadp/development/application"
}

variable "cloudwatch_log_retention_in_days" {
  description = "Retention for the application log group."
  type        = number
  default     = 7
}

variable "default_tags" {
  description = "Default tags applied to all resources via the AWS provider."
  type        = map(string)
  default = {
    Project     = "multi-env-aws-delivery-platform"
    ManagedBy   = "terraform"
    Environment = "dev"
    Component   = "networking"
  }
}
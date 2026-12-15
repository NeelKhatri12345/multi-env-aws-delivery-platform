variable "aws_region" {
  description = "AWS region for the production environment."
  type        = string
  default     = "ap-south-1"
}

variable "name_prefix" {
  description = "Resource naming prefix for production resources."
  type        = string
  default     = "meadp-prod"
}

variable "dev_state_bucket" {
  description = "S3 bucket holding the development Terraform state (shared platform resources)."
  type        = string
  default     = "meadp-tfstate-a4a4257d"
}

variable "dev_state_key" {
  description = "S3 object key for the development Terraform state."
  type        = string
  default     = "env/dev/terraform.tfstate"
}

variable "enable_compute" {
  # Production compute is intentionally enabled following the Phase 8A readiness
  # review and Phase 8B monitoring/SSM deployment preparation.
  description = "Create the production EC2 instance, CloudWatch monitoring, and production-scoped GitHub Actions SendCommand policy."
  type        = bool
  default     = true
}

variable "ec2_instance_type" {
  description = "Production EC2 instance type (used when enable_compute is true)."
  type        = string
  default     = "t3.small"
}

variable "ec2_root_volume_size" {
  description = "Production EC2 root volume size in GiB (used when enable_compute is true)."
  type        = number
  default     = 30
}

variable "application_log_group_name" {
  description = "CloudWatch Log Group for production application logs (destination only, used when enable_compute is true)."
  type        = string
  default     = "/meadp/production/application"
}

variable "cloudwatch_log_retention_in_days" {
  description = "Retention for the production application log group."
  type        = number
  default     = 7
}

variable "default_tags" {
  description = "Default tags applied to all production resources via the AWS provider."
  type        = map(string)
  default = {
    Project     = "multi-env-aws-delivery-platform"
    ManagedBy   = "terraform"
    Environment = "production"
    Component   = "platform"
  }
}
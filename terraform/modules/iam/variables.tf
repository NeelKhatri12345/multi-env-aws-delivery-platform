variable "name_prefix" {
  description = "Prefix for IAM resource names (include environment, e.g. meadp-dev or meadp-prod)."
  type        = string
}

variable "role_name" {
  description = "Optional override for the EC2 IAM role name. Defaults to {name_prefix}-ec2-ssm."
  type        = string
  default     = null
}

variable "instance_profile_name" {
  description = "Optional override for the instance profile name. Defaults to {name_prefix}-ec2-ssm."
  type        = string
  default     = null
}

variable "ecr_repository_arns" {
  description = "ECR repository ARNs granted pull access (GetAuthorizationToken is always scoped to *)."
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Tags applied to IAM resources that support tagging."
  type        = map(string)
  default     = {}
}
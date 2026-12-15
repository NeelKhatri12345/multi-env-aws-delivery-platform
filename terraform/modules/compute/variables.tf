variable "name_prefix" {
  description = "Prefix for compute resource names (include environment)."
  type        = string
}

variable "vpc_id" {
  description = "VPC where the instance and security group are created."
  type        = string
}

variable "subnet_id" {
  description = "Subnet for the EC2 instance."
  type        = string
}

variable "instance_profile_name" {
  description = "IAM instance profile name for SSM and ECR pull."
  type        = string
}

variable "ami_ssm_parameter" {
  description = "SSM parameter path for the AMI ID (Amazon Linux 2023 recommended)."
  type        = string
  default     = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

variable "instance_type" {
  description = "EC2 instance type."
  type        = string
  default     = "t3.small"
}

variable "root_volume_size" {
  description = "Root EBS volume size in GiB."
  type        = number
  default     = 30
}

variable "associate_public_ip_address" {
  description = "Assign a public IPv4 address (required for outbound internet without NAT in public subnets)."
  type        = bool
  default     = true
}

variable "user_data" {
  description = "EC2 user data script (plain text; provider handles encoding)."
  type        = string
}

variable "tags" {
  description = "Tags applied to compute resources."
  type        = map(string)
  default     = {}
}
variable "name_prefix" {
  description = "Prefix for networking resource Name tags and naming."
  type        = string
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.0.0.0/16"
}

variable "availability_zones" {
  description = "Two availability zones for public subnets (must be distinct)."
  type        = list(string)

  validation {
    condition     = length(var.availability_zones) == 2 && var.availability_zones[0] != var.availability_zones[1]
    error_message = "Exactly two distinct availability zones are required."
  }
}

variable "public_subnet_cidrs" {
  description = "CIDR blocks for public subnets (one per availability zone)."
  type        = list(string)

  validation {
    condition     = length(var.public_subnet_cidrs) == 2
    error_message = "Exactly two public subnet CIDR blocks are required."
  }
}

variable "map_public_ip_on_launch" {
  description = "Assign public IPv4 addresses to instances launched in public subnets (required for outbound internet without NAT in v1)."
  type        = bool
  default     = true
}

variable "public_subnet_name_prefixes" {
  description = "Name tag prefix per public subnet (length 2). Defaults to name_prefix for both subnets when null."
  type        = list(string)
  default     = null

  validation {
    condition     = var.public_subnet_name_prefixes == null || length(var.public_subnet_name_prefixes) == 2
    error_message = "public_subnet_name_prefixes must contain exactly two entries when set."
  }
}

variable "public_subnet_tags" {
  description = "Additional tags per public subnet, keyed by index (0, 1)."
  type        = map(map(string))
  default     = {}
}

variable "tags" {
  description = "Tags applied to all networking resources."
  type        = map(string)
  default     = {}
}
variable "name_prefix" {
  description = "Prefix for alarm names and tags (include environment)."
  type        = string
}

variable "ec2_instance_id" {
  description = "EC2 instance ID for AWS/EC2 metric alarms."
  type        = string
}

variable "application_log_group_name" {
  description = "CloudWatch Log Group name reserved for future application logs."
  type        = string
}

variable "log_retention_in_days" {
  description = "Log group retention in days (prevents indefinite storage)."
  type        = number
  default     = 7
}

variable "cpu_alarm_threshold" {
  description = "CPU utilization percentage threshold."
  type        = number
  default     = 80
}

variable "tags" {
  description = "Tags applied to CloudWatch resources that support tagging."
  type        = map(string)
  default     = {}
}
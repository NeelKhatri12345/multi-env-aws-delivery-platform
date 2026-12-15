variable "oidc_provider_arn" {
  description = "ARN of the existing GitHub Actions IAM OIDC provider (not created by this module)."
  type        = string
}

variable "role_name" {
  description = "Name of the IAM role GitHub Actions will assume."
  type        = string
}

variable "github_oidc_subject" {
  description = "Exact token.actions.githubusercontent.com:sub claim allowed to assume the role."
  type        = string
}

variable "oidc_audience" {
  description = "Required token.actions.githubusercontent.com:aud claim."
  type        = string
  default     = "sts.amazonaws.com"
}

variable "tags" {
  description = "Tags applied to the IAM role."
  type        = map(string)
  default     = {}
}
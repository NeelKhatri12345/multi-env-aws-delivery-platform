output "role_name" {
  description = "IAM role name for GitHub Actions."
  value       = aws_iam_role.github_actions.name
}

output "role_arn" {
  description = "IAM role ARN for GitHub Actions workflow configuration."
  value       = aws_iam_role.github_actions.arn
}

output "oidc_provider_arn" {
  description = "ARN of the existing GitHub OIDC provider (data source)."
  value       = data.aws_iam_openid_connect_provider.github.arn
}
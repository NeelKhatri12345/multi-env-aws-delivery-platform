output "repository_name" {
  description = "ECR repository name."
  value       = aws_ecr_repository.this.name
}

output "repository_arn" {
  description = "ECR repository ARN."
  value       = aws_ecr_repository.this.arn
}

output "repository_url" {
  description = "ECR repository URL for docker push/pull."
  value       = aws_ecr_repository.this.repository_url
}

output "registry_id" {
  description = "AWS account ID associated with the registry."
  value       = aws_ecr_repository.this.registry_id
}
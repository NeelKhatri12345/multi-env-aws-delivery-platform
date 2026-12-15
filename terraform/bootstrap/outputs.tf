output "state_bucket_name" {
  description = "Name of the S3 bucket used for Terraform remote state."
  value       = aws_s3_bucket.terraform_state.id
}

output "state_bucket_arn" {
  description = "ARN of the Terraform remote state bucket."
  value       = aws_s3_bucket.terraform_state.arn
}

output "state_bucket_region" {
  description = "AWS region of the remote state bucket."
  value       = var.aws_region
}

output "bootstrap_state_key" {
  description = "S3 object key to use when migrating this bootstrap stack's state into the bucket."
  value       = "bootstrap/terraform.tfstate"
}

output "random_bucket_suffix" {
  description = "Hex suffix appended to the bucket name for global uniqueness."
  value       = random_id.bucket_suffix.hex
}
output "ec2_role_name" {
  description = "Name of the EC2 IAM role for SSM-managed instances."
  value       = aws_iam_role.ec2_ssm.name
}

output "ec2_role_arn" {
  description = "ARN of the EC2 IAM role."
  value       = aws_iam_role.ec2_ssm.arn
}

output "ec2_instance_profile_name" {
  description = "Name of the IAM instance profile to attach to EC2 instances."
  value       = aws_iam_instance_profile.ec2_ssm.name
}

output "ec2_instance_profile_arn" {
  description = "ARN of the IAM instance profile (for compute module integration)."
  value       = aws_iam_instance_profile.ec2_ssm.arn
}
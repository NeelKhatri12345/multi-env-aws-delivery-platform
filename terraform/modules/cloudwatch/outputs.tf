output "cpu_alarm_name" {
  description = "CloudWatch alarm name for high CPU utilization."
  value       = aws_cloudwatch_metric_alarm.cpu_utilization.alarm_name
}

output "status_check_alarm_name" {
  description = "CloudWatch alarm name for EC2 status check failures."
  value       = aws_cloudwatch_metric_alarm.status_check_failed.alarm_name
}

output "application_log_group_name" {
  description = "CloudWatch Log Group name for future application logs."
  value       = aws_cloudwatch_log_group.application.name
}

output "application_log_group_arn" {
  description = "ARN of the application log group."
  value       = aws_cloudwatch_log_group.application.arn
}
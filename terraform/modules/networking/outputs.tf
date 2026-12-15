output "vpc_id" {
  description = "ID of the VPC."
  value       = aws_vpc.this.id
}

output "vpc_cidr_block" {
  description = "CIDR block of the VPC."
  value       = aws_vpc.this.cidr_block
}

output "internet_gateway_id" {
  description = "ID of the internet gateway."
  value       = aws_internet_gateway.this.id
}

output "public_subnet_ids" {
  description = "IDs of public subnets (index matches availability_zones)."
  value       = aws_subnet.public[*].id
}

output "public_subnet_arns" {
  description = "ARNs of public subnets."
  value       = aws_subnet.public[*].arn
}

output "public_subnet_availability_zones" {
  description = "Availability zones of public subnets."
  value       = aws_subnet.public[*].availability_zone
}

output "public_route_table_id" {
  description = "ID of the shared public route table."
  value       = aws_route_table.public.id
}
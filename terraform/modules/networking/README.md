# Networking module

Creates a single VPC with two **public** subnets in distinct availability zones, an internet gateway, one public route table (default route to the IGW), and subnet associations.

Designed for Version 1: **no NAT Gateway**, SSM-based instance access (no SSH in this module). Instances use `map_public_ip_on_launch` for outbound internet (ECR, SSM endpoints).

## Inputs

See `variables.tf` for `name_prefix`, `vpc_cidr`, `availability_zones`, `public_subnet_cidrs`, and tags.

## Outputs

`vpc_id`, `public_subnet_ids`, `internet_gateway_id`, `public_route_table_id`, and related attributes.
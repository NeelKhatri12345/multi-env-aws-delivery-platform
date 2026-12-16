# Networking module

Creates a single VPC with two **public** subnets in distinct availability zones, an internet gateway, one public route table (default route `0.0.0.0/0` → IGW), and a route-table association per public subnet.

## Design (Version 1 as built)

| Included | Not included |
|---|---|
| Shared VPC for Development and Production | Separate VPCs per environment |
| Public subnets + IGW | Private subnets |
| Public route table associations | NAT Gateway |
| `map_public_ip_on_launch` for outbound access | VPC endpoints |

SSM-based instance access replaces SSH; this module does not open management ports.

## Inputs

See `variables.tf` for `name_prefix`, `vpc_cidr`, `availability_zones`, `public_subnet_cidrs`, optional per-subnet name prefixes/tags, and tags.

## Outputs

`vpc_id`, `vpc_cidr_block`, `public_subnet_ids`, `internet_gateway_id`, `public_route_table_id`, and related attributes.

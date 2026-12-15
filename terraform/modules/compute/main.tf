data "aws_ssm_parameter" "ami" {
  name = var.ami_ssm_parameter
}

# No SSH (port 22); application ingress added when platform config defines ports.
resource "aws_security_group" "instance" {
  name        = "${var.name_prefix}-ec2-sg"
  description = "Security group for ${var.name_prefix} Docker host (SSM access, no SSH)"
  vpc_id      = var.vpc_id

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ec2-sg"
  })
}

resource "aws_vpc_security_group_egress_rule" "all" {
  security_group_id = aws_security_group.instance.id
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
  description       = "Allow outbound for SSM, ECR, and package repositories"
}

resource "aws_instance" "this" {
  ami                         = data.aws_ssm_parameter.ami.value
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [aws_security_group.instance.id]
  iam_instance_profile        = var.instance_profile_name
  associate_public_ip_address = var.associate_public_ip_address
  monitoring                  = false

  user_data                   = var.user_data
  user_data_replace_on_change = true

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size
    encrypted             = true
    delete_on_termination = true
  }

  tags = merge(var.tags, {
    Name = "${var.name_prefix}-ec2"
  })

  lifecycle {
    # Stopped instances may refresh associate_public_ip_address as false in AWS even when
    # launched with a public IPv4, which would force replacement. Subnet map_public_ip_on_launch
    # and launch-time association still allow a new auto-assigned public IP after start.
    ignore_changes = [
      associate_public_ip_address,
    ]
  }
}
data "aws_iam_policy_document" "ec2_assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Service"
      identifiers = ["ec2.amazonaws.com"]
    }

    actions = ["sts:AssumeRole"]
  }
}

locals {
  role_name               = coalesce(var.role_name, "${var.name_prefix}-ec2-ssm")
  instance_profile_name   = coalesce(var.instance_profile_name, "${var.name_prefix}-ec2-ssm")
  ssm_managed_core_policy = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

# EC2 instance role: SSM Session Manager and agent registration only (no SSH keys required).
resource "aws_iam_role" "ec2_ssm" {
  name               = local.role_name
  assume_role_policy = data.aws_iam_policy_document.ec2_assume_role.json

  tags = merge(var.tags, {
    Name = local.role_name
  })
}

resource "aws_iam_role_policy_attachment" "ec2_ssm_core" {
  role       = aws_iam_role.ec2_ssm.name
  policy_arn = local.ssm_managed_core_policy
}

data "aws_iam_policy_document" "ecr_pull" {
  count = length(var.ecr_repository_arns) > 0 ? 1 : 0

  statement {
    sid    = "ECRGetAuthorizationToken"
    effect = "Allow"
    actions = [
      "ecr:GetAuthorizationToken",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ECRPullFromRepository"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:GetDownloadUrlForLayer",
      "ecr:BatchGetImage",
    ]
    resources = var.ecr_repository_arns
  }
}

resource "aws_iam_role_policy" "ecr_pull" {
  count = length(var.ecr_repository_arns) > 0 ? 1 : 0

  name   = "${local.role_name}-ecr-pull"
  role   = aws_iam_role.ec2_ssm.id
  policy = data.aws_iam_policy_document.ecr_pull[0].json
}

resource "aws_iam_instance_profile" "ec2_ssm" {
  name = local.instance_profile_name
  role = aws_iam_role.ec2_ssm.name

  tags = merge(var.tags, {
    Name = local.instance_profile_name
  })
}
data "aws_caller_identity" "current" {}

locals {
  dev_ec2_instance_arn = "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/${module.compute.instance_id}"
}

data "aws_iam_policy_document" "github_actions_ssm_deploy" {
  statement {
    sid    = "SSMSendCommandScoped"
    effect = "Allow"
    actions = [
      "ssm:SendCommand",
    ]
    resources = [
      aws_ssm_document.deploy_platform_demo.arn,
      local.dev_ec2_instance_arn,
    ]
  }

  statement {
    sid    = "SSMGetCommandInvocation"
    effect = "Allow"
    actions = [
      "ssm:GetCommandInvocation",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_role_policy" "github_actions_ssm_deploy" {
  name   = "meadp-github-actions-ssm-deploy"
  role   = module.github_actions_oidc.role_name
  policy = data.aws_iam_policy_document.github_actions_ssm_deploy.json
}
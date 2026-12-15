data "aws_caller_identity" "current" {}

locals {
  # Only meaningful once the production instance exists; guarded by the same
  # enable_compute condition as module.compute so this never resolves to an
  # instance ARN for a nonexistent instance.
  prod_ec2_instance_arn = var.enable_compute ? "arn:aws:ec2:${var.aws_region}:${data.aws_caller_identity.current.account_id}:instance/${module.compute[0].instance_id}" : null
}

# Instance-specific SendCommand access is withheld entirely until production
# compute is enabled, so the GitHub Actions role never holds a dangling
# permission referencing an instance that does not exist.
data "aws_iam_policy_document" "github_actions_ssm_deploy_prod" {
  count = var.enable_compute ? 1 : 0

  statement {
    sid    = "SSMSendCommandScopedProd"
    effect = "Allow"
    actions = [
      "ssm:SendCommand",
    ]
    resources = [
      aws_ssm_document.deploy_platform_demo_prod.arn,
      local.prod_ec2_instance_arn,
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

resource "aws_iam_role_policy" "github_actions_ssm_deploy_prod" {
  count = var.enable_compute ? 1 : 0

  name   = "meadp-github-actions-ssm-deploy-prod"
  role   = data.terraform_remote_state.dev.outputs.github_actions_role_name
  policy = data.aws_iam_policy_document.github_actions_ssm_deploy_prod[0].json
}
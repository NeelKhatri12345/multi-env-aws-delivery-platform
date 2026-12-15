data "aws_iam_policy_document" "github_actions_ecr_push" {
  statement {
    sid    = "ECRGetAuthorizationToken"
    effect = "Allow"
    actions = [
      "ecr:GetAuthorizationToken",
    ]
    resources = ["*"]
  }

  statement {
    sid    = "ECRPushToPlatformDemoRepository"
    effect = "Allow"
    actions = [
      "ecr:BatchCheckLayerAvailability",
      "ecr:CompleteLayerUpload",
      "ecr:InitiateLayerUpload",
      "ecr:PutImage",
      "ecr:UploadLayerPart",
      "ecr:BatchGetImage",
    ]
    resources = [module.ecr.repository_arn]
  }
}

resource "aws_iam_role_policy" "github_actions_ecr_push" {
  name   = "meadp-github-actions-ecr-push"
  role   = module.github_actions_oidc.role_name
  policy = data.aws_iam_policy_document.github_actions_ecr_push.json
}
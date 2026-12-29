resource "aws_iam_role" "web_deploy" {
  name = "routenet-github-web-deploy"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = { StringEquals = {
        "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub" = [
          "repo:Ashan-Dissanayake/RouteNetLKClientApplication:ref:refs/heads/master",
          "repo:Ashan-Dissanayake@109360421/RouteNetLKClientApplication@1043358484:ref:refs/heads/master"
        ]
      } }
    }]
  })
}

resource "aws_iam_role_policy" "web_deploy" {
  name = "web-deploy"
  role = aws_iam_role.web_deploy.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = ["s3:ListBucket", "s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
        Resource = [
          "arn:aws:s3:::routenet-prod-frontend-${data.aws_caller_identity.me.account_id}",
          "arn:aws:s3:::routenet-prod-frontend-${data.aws_caller_identity.me.account_id}/*"
        ]
      },
      { Effect = "Allow", Action = "cloudfront:CreateInvalidation", Resource = "*" }
    ]
  })
}

output "web_deploy_role_arn" { value = aws_iam_role.web_deploy.arn }

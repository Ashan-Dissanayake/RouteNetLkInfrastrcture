resource "aws_iam_role" "app_build" {
  name = "routenet-github-app-build"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = { StringEquals = {
        "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub" = [
          "repo:Ashan-Dissanayake/RouteNetLKServerApplication:ref:refs/heads/master",
          "repo:Ashan-Dissanayake@109360421/RouteNetLKServerApplication@1019894943:ref:refs/heads/master"
        ]
      } }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "app_build" {
  role       = aws_iam_role.app_build.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
}

resource "aws_iam_role_policy" "app_deploy" {
  name = "ecs-deploy"
  role = aws_iam_role.app_build.name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ecs:DescribeTaskDefinition", "ecs:RegisterTaskDefinition", "ecs:DescribeServices", "ecs:UpdateService"]
        Resource = "*"
      },
      {
        Effect    = "Allow"
        Action    = "iam:PassRole"
        Resource  = "arn:aws:iam::${data.aws_caller_identity.me.account_id}:role/routenet-prod-ecs-*"
        Condition = { StringEquals = { "iam:PassedToService" = "ecs-tasks.amazonaws.com" } }
      }
    ]
  })
}

output "app_build_role_arn" {
  value = aws_iam_role.app_build.arn
}

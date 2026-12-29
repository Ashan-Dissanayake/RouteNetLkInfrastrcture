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
          "repo:Ashan-Dissanayake/RouteNetLKServerApplication:ref:refs/heads/main",
          "repo:Ashan-Dissanayake@109360421/RouteNetLKServerApplication@1019894943:ref:refs/heads/main"
        ]
      } }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "app_build" {
  role       = aws_iam_role.app_build.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser"
}

output "app_build_role_arn" {
  value = aws_iam_role.app_build.arn
}

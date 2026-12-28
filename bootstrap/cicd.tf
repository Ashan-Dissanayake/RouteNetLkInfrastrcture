locals {
  sub = "repo:Ashan-Dissanayake@109360421/RouteNetLkInfrastrcture@1512780603"
  roles = {
    plan  = { sub = "pull_request", policy = "ReadOnlyAccess" }
    apply = { sub = "ref:refs/heads/main", policy = "AdministratorAccess" }
  }
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

resource "aws_iam_role" "github" {
  for_each = local.roles
  name     = "routenet-github-${each.key}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Condition = { StringEquals = {
        "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub" = "${local.sub}:${each.value.sub}"
      } }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "github" {
  for_each   = local.roles
  role       = aws_iam_role.github[each.key].name
  policy_arn = "arn:aws:iam::aws:policy/${each.value.policy}"
}

output "role_arns" {
  value = { for k, r in aws_iam_role.github : k => r.arn }
}

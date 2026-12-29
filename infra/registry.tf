resource "aws_ecr_repository" "app" {
  name                 = "routenet-prod-backend"
  image_tag_mutability = "IMMUTABLE"
  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_secretsmanager_secret" "app" {
  name = "routenet-prod/app"
}

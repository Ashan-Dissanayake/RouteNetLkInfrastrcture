module "compute" {
  source             = "../modules/compute"
  name               = "routenet-prod"
  region             = "ap-south-1"
  vpc_id             = module.network.vpc_id
  subnet_ids         = module.network.app_subnet_ids
  alb_sg_id          = module.security.sg_ids["alb"]
  ecs_sg_id          = module.security.sg_ids["ecs"]
  execution_role_arn = module.security.role_arns["execution"]
  task_role_arn      = module.security.role_arns["task"]
  image              = "${aws_ecr_repository.app.repository_url}:f8021d9c24e480a6ab206b2e9c57d42d2af010a0"
  cors_origin        = module.frontend.url
  db_host            = module.database.endpoint
  db_secret_arn      = module.database.secret_arn
  app_secret_arn     = aws_secretsmanager_secret.app.arn
}


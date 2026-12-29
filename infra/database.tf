module "database" {
  source        = "../modules/database"
  name          = "routenet-prod"
  subnet_ids    = module.network.db_subnet_ids
  sg_id         = module.security.sg_ids["rds"]
  task_role_arn = module.security.role_arns["task"]
}

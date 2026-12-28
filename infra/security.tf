module "security" {
  source            = "../modules/security"
  name              = "routenet-prod"
  region            = "ap-south-1"
  vpc_id            = module.network.vpc_id
  vpc_cidr          = "172.16.0.0/16"
  public_subnet_ids = module.network.public_subnet_ids
  app_subnet_ids    = module.network.app_subnet_ids
  db_subnet_ids     = module.network.db_subnet_ids
}

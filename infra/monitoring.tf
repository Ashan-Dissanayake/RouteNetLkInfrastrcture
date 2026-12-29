module "monitoring" {
  source     = "../modules/monitoring"
  name       = "routenet-prod"
  vpc_id     = module.network.vpc_id
  alb_suffix = module.compute.alb_suffix
  tg_suffix  = module.compute.tg_suffix
  cluster    = module.compute.cluster_name
  service    = module.compute.service_name
  db_id      = "routenet-prod-db"
}

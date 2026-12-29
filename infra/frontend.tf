module "frontend" {
  source       = "../modules/frontend"
  providers    = { aws = aws, aws.us_east_1 = aws.us_east_1 }
  name         = "routenet-prod"
  alb_arn      = module.compute.alb_arn
  alb_dns_name = module.compute.alb_dns_name
}

output "frontend_bucket" { value = module.frontend.bucket }
output "distribution_id" { value = module.frontend.distribution_id }
output "app_url" { value = module.frontend.url }

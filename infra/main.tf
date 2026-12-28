module "network" {
  source   = "../modules/network"
  name     = "routenet-prod"
  region   = "ap-south-1"
  vpc_cidr = "172.16.0.0/16"
}

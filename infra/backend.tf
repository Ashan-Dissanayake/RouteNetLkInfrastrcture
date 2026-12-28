terraform {
  required_version = ">= 1.11"
  backend "s3" {
    bucket       = "<bucket>"
    key          = "prod/terraform.tfstate"
    region       = "ap-south-1"
    encrypt      = true
    use_lockfile = true
  }
}

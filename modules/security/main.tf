data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

data "aws_ec2_managed_prefix_list" "s3" {
  name = "com.amazonaws.${var.region}.s3"
}

resource "aws_security_group" "this" {
  for_each = toset(["alb", "ecs", "rds"])
  name     = "${var.name}-${each.key}-sg"
  vpc_id   = var.vpc_id
  tags     = { Name = "${var.name}-${each.key}-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "alb" {
  security_group_id = aws_security_group.this["alb"].id
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront.id
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_egress_rule" "alb_ecs" {
  security_group_id            = aws_security_group.this["alb"].id
  referenced_security_group_id = aws_security_group.this["ecs"].id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

resource "aws_vpc_security_group_ingress_rule" "ecs" {
  security_group_id            = aws_security_group.this["ecs"].id
  referenced_security_group_id = aws_security_group.this["alb"].id
  ip_protocol                  = "tcp"
  from_port                    = 8080
  to_port                      = 8080
}

resource "aws_vpc_security_group_egress_rule" "ecs_rds" {
  security_group_id            = aws_security_group.this["ecs"].id
  referenced_security_group_id = aws_security_group.this["rds"].id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}

resource "aws_vpc_security_group_egress_rule" "ecs_endpoints" {
  security_group_id = aws_security_group.this["ecs"].id
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_egress_rule" "ecs_s3" {
  security_group_id = aws_security_group.this["ecs"].id
  prefix_list_id    = data.aws_ec2_managed_prefix_list.s3.id
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_vpc_security_group_ingress_rule" "rds" {
  security_group_id            = aws_security_group.this["rds"].id
  referenced_security_group_id = aws_security_group.this["ecs"].id
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
}

locals {
  any = "0.0.0.0/0"
  vpc = var.vpc_cidr

  # [from_port, to_port, cidr]
  nacls = {
    public = {
      subnets = var.public_subnet_ids
      in      = [[80, 80, local.vpc], [443, 443, local.vpc], [587, 587, local.vpc], [1024, 65535, local.any]]
      out     = [[587, 587, local.any], [80, 80, local.any], [443, 443, local.any], [1024, 65535, local.vpc]]
    }
    app = {
      subnets = var.app_subnet_ids
      in      = [[80, 80, local.any], [443, 443, local.vpc], [8080, 8080, local.vpc], [1024, 65535, local.any]]
      out     = [[587, 587, local.any], [443, 443, local.any], [3306, 3306, local.vpc], [8080, 8080, local.vpc], [1024, 65535, local.any], [80, 80, local.vpc]]
    }
    db = {
      subnets = var.db_subnet_ids
      in      = [[3306, 3306, local.vpc]]
      out     = [[1024, 65535, local.vpc]]
    }
  }
}

resource "aws_network_acl" "this" {
  for_each   = local.nacls
  vpc_id     = var.vpc_id
  subnet_ids = each.value.subnets
  tags       = { Name = "${var.name}-${each.key}-nacl" }

  dynamic "ingress" {
    for_each = each.value.in
    content {
      rule_no    = 100 + ingress.key * 10
      protocol   = "tcp"
      action     = "allow"
      from_port  = ingress.value[0]
      to_port    = ingress.value[1]
      cidr_block = ingress.value[2]
    }
  }

  dynamic "egress" {
    for_each = each.value.out
    content {
      rule_no    = 100 + egress.key * 10
      protocol   = "tcp"
      action     = "allow"
      from_port  = egress.value[0]
      to_port    = egress.value[1]
      cidr_block = egress.value[2]
    }
  }
}

resource "aws_iam_role" "ecs" {
  for_each = toset(["execution", "task"])
  name     = "${var.name}-ecs-${each.key}"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.ecs["execution"].name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_vpc_security_group_egress_rule" "ecs_smtp" {
  security_group_id = aws_security_group.this["ecs"].id
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 587
  to_port           = 587
}


data "aws_security_group" "cf_vpc_origin" {
  name   = "CloudFront-VPCOrigins-Service-SG"
  vpc_id = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "alb_vpc_origin" {
  security_group_id            = aws_security_group.this["alb"].id
  referenced_security_group_id = data.aws_security_group.cf_vpc_origin.id
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
}


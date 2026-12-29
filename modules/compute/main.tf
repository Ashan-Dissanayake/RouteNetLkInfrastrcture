locals {
  svc = "${var.name}-backend"
}

resource "aws_cloudwatch_log_group" "app" {
  name              = "/aws/ecs/${local.svc}"
  retention_in_days = 30
}

resource "aws_iam_role_policy" "secrets" {
  name = "read-app-secrets"
  role = element(split("/", var.execution_role_arn), 1)
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = "secretsmanager:GetSecretValue"
      Resource = [var.db_secret_arn, var.app_secret_arn]
    }]
  })
}

resource "aws_lb" "this" {
  name            = "${var.name}-alb"
  internal        = true
  subnets         = var.subnet_ids
  security_groups = [var.alb_sg_id]
  idle_timeout    = 120
}

resource "aws_lb_target_group" "app" {
  name        = "${var.name}-tg"
  port        = 8080
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = var.vpc_id
  health_check {
    path    = "/actuator/health"
    matcher = "200"
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"
  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.app.arn
  }
}

resource "aws_ecs_cluster" "this" {
  name = var.name
}

resource "aws_ecs_task_definition" "app" {
  family                   = local.svc
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = 512
  memory                   = 1024
  execution_role_arn       = var.execution_role_arn
  task_role_arn            = var.task_role_arn

  container_definitions = jsonencode([{
    name         = "backend"
    image        = var.image
    essential    = true
    portMappings = [{ containerPort = 8080, protocol = "tcp" }]
    environment = [
      { name = "SPRING_PROFILES_ACTIVE", value = "prod" },
      { name = "SPRING_JPA_HIBERNATE_DDL_AUTO", value = "update" },
      { name = "DB_HOST", value = var.db_host },
      { name = "CORS_ALLOWED_ORIGINS", value = var.cors_origin },
      { name = "DB_URL", value = "jdbc:mysql://${var.db_host}:3306/routenet?sslMode=REQUIRED" }
    ]
    secrets = concat(
      [
        { name = "DB_USERNAME", valueFrom = "${var.db_secret_arn}:username::" },
        { name = "DB_PASSWORD", valueFrom = "${var.db_secret_arn}:password::" }
      ],
      [for k in ["JWT_SECRET", "ADMIN_USER_PASSWORD", "MAIL_USERNAME", "MAIL_PASSWORD"] :
      { name = k, valueFrom = "${var.app_secret_arn}:${k}::" }]
    )
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.app.name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = "app"
      }
    }
  }])
}

resource "aws_ecs_service" "app" {
  name                              = local.svc
  cluster                           = aws_ecs_cluster.this.id
  task_definition                   = aws_ecs_task_definition.app.arn
  desired_count                     = 1
  launch_type                       = "FARGATE"
  health_check_grace_period_seconds = 240

  network_configuration {
    subnets          = var.subnet_ids
    security_groups  = [var.ecs_sg_id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.app.arn
    container_name   = "backend"
    container_port   = 8080
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  lifecycle {
    ignore_changes = [task_definition, desired_count]
  }

  depends_on = [aws_lb_listener.http, aws_iam_role_policy.secrets]
}

output "alb_arn" { value = aws_lb.this.arn }
output "alb_dns_name" { value = aws_lb.this.dns_name }


output "alb_suffix" { value = aws_lb.this.arn_suffix }
output "tg_suffix" { value = aws_lb_target_group.app.arn_suffix }
output "cluster_name" { value = aws_ecs_cluster.this.name }
output "service_name" { value = aws_ecs_service.app.name }

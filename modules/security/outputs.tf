output "sg_ids" { value = { for k, s in aws_security_group.this : k => s.id } }
output "role_arns" { value = { for k, r in aws_iam_role.ecs : k => r.arn } }

output "buckets" {
  description = "Service -> bucket. Hand each to its service as S3_BUCKET."
  value       = { for svc, s in var.services : svc => s.bucket }
}

output "dev_irsa_role_arns" {
  description = "Annotate each dev ServiceAccount with its role: eks.amazonaws.com/role-arn."
  value       = { for svc, r in aws_iam_role.dev_irsa : svc => r.arn }
}

output "prod_irsa_role_arns" {
  description = "Annotate each Topia prod ServiceAccount with its role: eks.amazonaws.com/role-arn."
  value       = { for svc, r in aws_iam_role.prod_irsa : svc => r.arn }
}

output "ecs_task_role_arns" {
  description = "Prod ECS task roles granted access, by account."
  value       = local.task_roles
}

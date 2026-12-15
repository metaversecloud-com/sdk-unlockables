variable "app_name" {
  description = "Repository name; prefixes every role and policy name."
  type        = string
}

variable "tenant" {
  description = "Tenant of this account in infra-terraform's naming (topia, stride, sspace)."
  type        = string
}

variable "services" {
  description = "Services running in this account: service key -> identity policy JSON (read/write on its bucket)."
  type        = map(string)
}

variable "ecs_task_roles" {
  description = <<-EOT
    Attach the policy to the ECS Fargate task roles "<tenant>-prod-<service>-task"
    (created by infra-terraform). Set to false and apply BEFORE SDK ECS is
    removed from this account: those roles are created without
    force_detach_policies, so deleting one fails while this attachment exists.
  EOT
  type        = bool
}

variable "eks" {
  description = "EKS cluster in this account and the apps namespace. null until the account has one: no IRSA roles until then."
  type = object({
    cluster_name = string
    namespace    = string
  })
  default = null
}

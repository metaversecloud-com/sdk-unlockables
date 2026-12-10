variable "app_name" {
  description = "Repository name. Used for tags and for the STS session name on every assumed role."
  type        = string
  default     = "sdk-unlockables"
}

variable "region" {
  type    = string
  default = "us-east-1"
}

variable "accounts" {
  description = <<-EOT
    AWS accounts this app is deployed into. The KEYS are fixed: providers.tf
    declares one aliased provider per key and Terraform cannot build provider
    configurations dynamically, so adding an account means adding a provider
    block and the resources that use it, not just an entry here.
  EOT
  type = object({
    dev         = string
    topia_prod  = string
    stride_prod = string
    sspace_prod = string
  })
  default = {
    dev         = "368076259134"
    topia_prod  = "471112828260"
    stride_prod = "637423291416"
    sspace_prod = "637423330669"
  }
}

variable "services" {
  description = <<-EOT
    The app's services that use S3, keyed by ECS service key
    ("<service_name><instance index>", as infra-terraform's ecs module builds
    it). For each one:
      bucket        S3 bucket the service reads and writes (its S3_BUCKET).
      prod_accounts The prod accounts whose ECS Fargate task role
                    "<tenant>-prod-<service>-task" exists and gets the grant.
      cors_methods  Methods the browser may use on the bucket.
  EOT
  type = map(object({
    bucket        = string
    prod_accounts = set(string)
    cors_methods  = optional(list(string), ["GET"])
  }))
  default = {
    unlock0 = {
      bucket        = "sdk-emunlock"
      prod_accounts = ["topia_prod", "stride_prod", "sspace_prod"]
    }
  }

  validation {
    condition = alltrue(flatten([
      for s in var.services : [for a in s.prod_accounts : contains(["topia_prod", "stride_prod", "sspace_prod"], a)]
    ]))
    error_message = "prod_accounts entries must be topia_prod, stride_prod or sspace_prod."
  }
}

variable "create_buckets" {
  description = <<-EOT
    Create the buckets in topia-sdk-prod. Leave false until the migration
    window: the bucket names are global and still taken by the old buckets,
    so this can only be flipped to true after those are deleted (see
    README.md, "Bucket migration"). The IAM side works either way, because
    grants are by bucket ARN, which does not include the account.
  EOT
  type        = bool
  default     = false
}

variable "eks_dev" {
  description = <<-EOT
    Dev EKS cluster and the namespace the app pods run in. Each service's pod
    runs as "<service>-sa" (sdk-gitops service template) and must carry the
    eks.amazonaws.com/role-arn annotation from the dev_irsa_role_arns output.
  EOT
  type = object({
    cluster_name = string
    namespace    = string
  })
  default = {
    cluster_name = "Topia-dev-SDK-Apps"
    namespace    = "sdk-apps-dev"
  }
}

variable "eks_prod" {
  description = "Topia prod EKS cluster (topia-sdk-prod account) and namespace. Same shape as eks_dev."
  type = object({
    cluster_name = string
    namespace    = string
  })
  default = {
    cluster_name = "topia-prod-sdk"
    namespace    = "sdk-apps-prod"
  }
}

variable "topia_prod_ecs" {
  description = <<-EOT
    Keep the bucket grant on the Topia prod ECS task roles. Set to false and
    apply BEFORE the ECS services are removed from infra-terraform: the task
    roles are created without force_detach_policies, so deleting one fails
    while this workspace still has a policy attached to it.
  EOT
  type        = bool
  default     = true
}

variable "developer_role_arns" {
  description = "Human/CI roles allowed to seed objects by hand, as the old bucket policies granted. Empty to drop the grant."
  type        = list(string)
  default     = ["arn:aws:iam::471112828260:role/DevS3Access"]
}

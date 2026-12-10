locals {
  terrakube_role_arns = { for key, id in var.accounts : key => "arn:aws:iam::${id}:role/terrakube-role" }

  tenants = {
    topia_prod  = "topia"
    stride_prod = "stride"
    sspace_prod = "sspace"
  }

  # Bucket name -> settings. Services never share a bucket today; if two ever
  # do, this fails on the duplicate key instead of silently picking one.
  buckets = { for svc, s in var.services : s.bucket => { cors_methods = s.cors_methods } }

  created_buckets = var.create_buckets ? local.buckets : {}

  bucket_arns = { for svc, s in var.services : svc => "arn:aws:s3:::${s.bucket}" }

  # Fargate task roles created by infra-terraform's ecs module, named by the
  # cloudposse label there: "<tenant>-<environment>-<service>-task". Matched by
  # name, not looked up: those roles belong to the infra-terraform workspaces.
  task_roles = {
    for acct in keys(local.tenants) : acct => {
      for svc, s in var.services :
      svc => "arn:aws:iam::${var.accounts[acct]}:role/${local.tenants[acct]}-prod-${svc}-task"
      if contains(s.prod_accounts, acct)
    }
  }

  # Same names infra-terraform's aws/iam_sdk_apps_irsa.tf used, so the roles
  # that already exist are imported rather than recreated (imports.tf).
  dev_irsa_role_names  = { for svc in keys(var.services) : svc => "sdk-apps-dev-${svc}-irsa" }
  prod_irsa_role_names = { for svc in keys(var.services) : svc => "sdk-apps-prod-${svc}-irsa" }

  # Principals from OTHER accounts that need a bucket-policy statement. Inside
  # topia-sdk-prod an identity policy is enough, so its task and IRSA roles are
  # absent on purpose.
  bucket_foreign_principals = {
    for svc, s in var.services : s.bucket => concat(
      [for acct in ["stride_prod", "sspace_prod"] : local.task_roles[acct][svc] if contains(s.prod_accounts, acct)],
      ["arn:aws:iam::${var.accounts.dev}:role/${local.dev_irsa_role_names[svc]}"],
      var.developer_role_arns,
    )
  }

  dev_oidc_host         = replace(data.aws_eks_cluster.dev.identity[0].oidc[0].issuer, "https://", "")
  dev_oidc_provider_arn = "arn:aws:iam::${var.accounts.dev}:oidc-provider/${local.dev_oidc_host}"

  prod_oidc_host         = replace(data.aws_eks_cluster.prod.identity[0].oidc[0].issuer, "https://", "")
  prod_oidc_provider_arn = "arn:aws:iam::${var.accounts.topia_prod}:oidc-provider/${local.prod_oidc_host}"

  tags = {
    App       = var.app_name
    ManagedBy = "terrakube"
    Repo      = "metaversecloud-com/${var.app_name}"
  }
}

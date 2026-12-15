# Every role and policy here is this workspace's own, under names that do not
# collide with what infra-terraform created for the same apps (PL-*Bucket_policy,
# sdk-apps-<env>-<svc>-irsa). The two sets overlap until the ServiceAccounts
# move to these roles and SDK ECS is retired; then infra-terraform's set can go
# without breaking the apps.

# ── Prod: one call per account, each with that account's provider ──────────
#
# Policy "<repo>-<svc>-prod-bucket" in every account the service runs in,
# attached to the ECS task role while ECS runs (var.ecs_task_roles) and to an
# IRSA role "<repo>-<svc>-prod-irsa" where the account has a cluster
# (var.eks_prod). Annotate prod ServiceAccounts with prod_irsa_role_arns.

module "topia_prod" {
  source = "./modules/prod-account"

  app_name       = var.app_name
  tenant         = local.tenants.topia_prod
  services       = local.prod_services.topia_prod
  ecs_task_roles = var.ecs_task_roles.topia_prod
  eks            = var.eks_prod.topia_prod
}

module "stride_prod" {
  source = "./modules/prod-account"
  providers = {
    aws = aws.stride_prod
  }

  app_name       = var.app_name
  tenant         = local.tenants.stride_prod
  services       = local.prod_services.stride_prod
  ecs_task_roles = var.ecs_task_roles.stride_prod
  eks            = var.eks_prod.stride_prod
}

module "sspace_prod" {
  source = "./modules/prod-account"
  providers = {
    aws = aws.sspace_prod
  }

  app_name       = var.app_name
  tenant         = local.tenants.sspace_prod
  services       = local.prod_services.sspace_prod
  ecs_task_roles = var.ecs_task_roles.sspace_prod
  eks            = var.eks_prod.sspace_prod
}

# ── Dev: EKS IRSA ────────────────────────────────────────────────────────────
#
# Annotate the dev ServiceAccount with the dev_irsa_role_arns output or the
# pod falls back to the node identity and gets AccessDenied on the bucket.

resource "aws_iam_policy" "dev_irsa_bucket" {
  provider = aws.dev
  for_each = var.services

  name        = "${var.app_name}-${each.key}-dev-bucket"
  description = "Read/write access to ${each.value.bucket} for the ${each.key} pod on ${var.eks_dev.cluster_name}"
  policy      = data.aws_iam_policy_document.bucket_rw[each.key].json
}

resource "aws_iam_role" "dev_irsa" {
  provider = aws.dev
  for_each = var.services

  name               = local.dev_irsa_role_names[each.key]
  description        = "IRSA role for ${var.eks_dev.namespace}/${each.key}-sa on ${var.eks_dev.cluster_name}"
  assume_role_policy = data.aws_iam_policy_document.dev_irsa_assume[each.key].json
}

resource "aws_iam_role_policy_attachment" "dev_irsa_bucket" {
  provider = aws.dev
  for_each = var.services

  role       = aws_iam_role.dev_irsa[each.key].name
  policy_arn = aws_iam_policy.dev_irsa_bucket[each.key].arn
}

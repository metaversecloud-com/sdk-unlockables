# ── Topia prod (topia-sdk-prod, default provider) ────────────────────────────
#
# One policy per service, shared by the ECS task role and the EKS IRSA role,
# so both runtimes have identical access while the app moves from ECS to EKS.
# The ECS attachment is additive: infra-terraform's ecs module attaches its own
# policies (including the old PL-*Bucket_policy) to the same role, and two
# states each owning a different attachment on one role do not fight. What this
# workspace must NOT do is manage the task role itself.

resource "aws_iam_policy" "topia_prod_bucket" {
  for_each = var.services

  name        = "${each.value.bucket}-task-bucket"
  description = "Read/write access to ${each.value.bucket} for ${each.key} (ECS task and EKS pod)"
  policy      = data.aws_iam_policy_document.bucket_rw[each.key].json
}

resource "aws_iam_role_policy_attachment" "topia_prod_task_bucket" {
  for_each = var.topia_prod_ecs ? local.task_roles.topia_prod : {}

  role       = "${local.tenants.topia_prod}-prod-${each.key}-task"
  policy_arn = aws_iam_policy.topia_prod_bucket[each.key].arn
}

# EKS IRSA on topia-prod-sdk. Annotate the prod ServiceAccount with the
# prod_irsa_role_arns output.
resource "aws_iam_role" "prod_irsa" {
  for_each = var.services

  name               = local.prod_irsa_role_names[each.key]
  description        = "IRSA role for ${var.eks_prod.namespace}/${each.key}-sa on ${var.eks_prod.cluster_name}"
  assume_role_policy = data.aws_iam_policy_document.prod_irsa_assume[each.key].json
}

resource "aws_iam_role_policy_attachment" "prod_irsa_bucket" {
  for_each = var.services

  role       = aws_iam_role.prod_irsa[each.key].name
  policy_arn = aws_iam_policy.topia_prod_bucket[each.key].arn
}

# ── Stride prod: ECS task roles ──────────────────────────────────────────────

resource "aws_iam_policy" "stride_prod_bucket" {
  provider = aws.stride_prod
  for_each = local.task_roles.stride_prod

  name        = "${var.services[each.key].bucket}-task-bucket"
  description = "Read/write access to ${var.services[each.key].bucket} for the ${each.key} ECS task"
  policy      = data.aws_iam_policy_document.bucket_rw[each.key].json
}

resource "aws_iam_role_policy_attachment" "stride_prod_task_bucket" {
  provider = aws.stride_prod
  for_each = local.task_roles.stride_prod

  role       = "${local.tenants.stride_prod}-prod-${each.key}-task"
  policy_arn = aws_iam_policy.stride_prod_bucket[each.key].arn
}

# ── SchoolSpace prod: ECS task roles ─────────────────────────────────────────

resource "aws_iam_policy" "sspace_prod_bucket" {
  provider = aws.sspace_prod
  for_each = local.task_roles.sspace_prod

  name        = "${var.services[each.key].bucket}-task-bucket"
  description = "Read/write access to ${var.services[each.key].bucket} for the ${each.key} ECS task"
  policy      = data.aws_iam_policy_document.bucket_rw[each.key].json
}

resource "aws_iam_role_policy_attachment" "sspace_prod_task_bucket" {
  provider = aws.sspace_prod
  for_each = local.task_roles.sspace_prod

  role       = "${local.tenants.sspace_prod}-prod-${each.key}-task"
  policy_arn = aws_iam_policy.sspace_prod_bucket[each.key].arn
}

# ── Dev: EKS IRSA ────────────────────────────────────────────────────────────
#
# The pod gets its own role instead of borrowing the node role. Annotate the
# ServiceAccount with the dev_irsa_role_arns output or the pod falls back to
# the node identity and gets AccessDenied on the bucket.

resource "aws_iam_role" "dev_irsa" {
  provider = aws.dev
  for_each = var.services

  name               = local.dev_irsa_role_names[each.key]
  description        = "IRSA role for ${var.eks_dev.namespace}/${each.key}-sa on ${var.eks_dev.cluster_name}"
  assume_role_policy = data.aws_iam_policy_document.dev_irsa_assume[each.key].json
}

resource "aws_iam_policy" "dev_irsa_bucket" {
  provider = aws.dev
  for_each = var.services

  name        = "sdk-apps-dev-${each.key}-bucket"
  description = "Read/write access to ${each.value.bucket} for the ${each.key} dev pod"
  policy      = data.aws_iam_policy_document.bucket_rw[each.key].json
}

resource "aws_iam_role_policy_attachment" "dev_irsa_bucket" {
  provider = aws.dev
  for_each = var.services

  role       = aws_iam_role.dev_irsa[each.key].name
  policy_arn = aws_iam_policy.dev_irsa_bucket[each.key].arn
}

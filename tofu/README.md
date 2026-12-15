# tofu/

AWS resources this app owns, applied by **Terrakube** (workspace
`sdk-unlockables`, folder `tofu`, OpenTofu). Same layout as sdk-toycoon's `tofu/`,
extended to a map of services because one repo can run several.

Until now these lived in `infra-terraform`: the buckets in the `s3_buckets`
variable of whichever account's workspace held them, the bucket policies
(`PL-*Bucket_policy`) in each account's `iam_policies` variable, and the IRSA
roles in `aws/iam_sdk_apps_irsa.tf`.

## What it creates

| Where | What |
| --- | --- |
| topia-sdk-prod `471112828260` | S3 bucket `sdk-emunlock` once `create_buckets = true` |
| topia-sdk-prod `471112828260` | policy `sdk-unlockables-unlock0-prod-bucket` → ECS task role `topia-prod-unlock0-task` + IRSA role `sdk-unlockables-unlock0-prod-irsa` (`sdk-apps-prod:unlock0-sa` on topia-prod-sdk) |
| stride-sdk-prod `637423291416` | policy `sdk-unlockables-unlock0-prod-bucket` → ECS task role `stride-prod-unlock0-task`; IRSA role once the account has an EKS cluster |
| schoolspace-prod `637423330669` | policy `sdk-unlockables-unlock0-prod-bucket` → ECS task role `sspace-prod-unlock0-task`; IRSA role once the account has an EKS cluster |
| dev / infra-sandbox `368076259134` | IRSA role `sdk-unlockables-unlock0-dev-irsa` + policy `sdk-unlockables-unlock0-dev-bucket` (`sdk-apps-dev:unlock0-sa`) |

Every bucket lives in **topia-sdk-prod** (`471112828260`). Every role and
policy here uses this workspace's own names
(`<repo>-<svc>-<env>-irsa`, `<repo>-<svc>-<env>-bucket`), never the ones
infra-terraform created for the same apps: the ECS task roles,
`PL-*Bucket_policy` and `sdk-apps-<env>-<svc>-irsa`. The two sets overlap
until the ServiceAccounts move to these roles and SDK ECS is retired, so
removing infra-terraform's set later breaks nothing here.

Every prod account the app runs in (Topia, Stride, SchoolSpace) gets the same
set from `modules/prod-account`: a `<repo>-<svc>-prod-bucket` policy, attached
to the ECS task role while SDK ECS runs there (`ecs_task_roles`) and to a
`<repo>-<svc>-prod-irsa` role once the account has an EKS cluster
(`eks_prod`). Only topia-prod-sdk exists today.

Cross-account access needs a grant on both sides: an identity policy on the
principal *and* the bucket policy's `CrossAccountReadWrite` statement. The
bucket policy names the Stride and SchoolSpace task roles and IRSA roles
(the latter before they exist), the dev IRSA roles (new and legacy) and the
developer role by `aws:PrincipalArn`, so a role that does not exist yet, or
is later deleted, does not invalidate it.

Before SDK ECS is removed from an account, set that account to `false` in
`ecs_task_roles` and apply, or deleting the task role fails on the attachment.

## How four accounts work from one workspace

Terrakube issues one web-identity JWT per job, and every account's
`terrakube-role` trusts `organization:topia-mgmt:workspace:*`. `providers.tf`
declares one aliased provider per account and only overrides `role_arn`.

## Bucket migration

`create_buckets` defaults to `false`. Merging this applies only the IAM side,
which works against the buckets where they are today, because a bucket ARN
does not include the account. (Cross-account to a bucket still in dev, the
prod roles also need that bucket's policy to allow them; the current policies
allow the prod account roots, except sdk-scavenger-hunt, which names task
roles only. The ECS task roles keep working throughout through their
`PL-*Bucket_policy`.)

The bucket names have to stay the same: the app stores full object URLs
(`https://<bucket>.s3.amazonaws.com/...`) in world data. S3 cannot rename a
bucket, and a name is global, so a bucket can only be recreated in
topia-sdk-prod after the old one is deleted. The steps, including the
off-hours window, are in the Linear ticket for this repo (parent EXP-536). In
short: copy to a temp bucket, delete the old bucket, flip `create_buckets` to
`true` and apply, copy back.

## Running it

Actions → **Tofu (plan / apply / destroy)**. A merge to `main` that touches
`tofu/` applies. The workflow calls the Terrakube API and waits; it never runs
tofu on the runner. It needs the org secret `TERRAKUBE_TOKEN`, and the
workspace must be listed in Doppler's `TERRAKUBE_WORKSPACES_VCS` with
`"aws_dynamic_credentials": true`.

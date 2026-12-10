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
| topia-sdk-prod `471112828260` | S3 bucket `sdk-emunlock`, once `create_buckets = true` |
| topia-sdk-prod `471112828260` | `sdk-emunlock-task-bucket` policy → `topia-prod-unlock0-task` and IRSA role `sdk-apps-prod-unlock0-irsa` |
| stride-sdk-prod `637423291416` | `sdk-emunlock-task-bucket` policy → `stride-prod-unlock0-task` |
| schoolspace-prod `637423330669` | `sdk-emunlock-task-bucket` policy → `sspace-prod-unlock0-task` |
| dev / infra-sandbox `368076259134` | IRSA role `sdk-apps-dev-unlock0-irsa` |

Every bucket lives in **topia-sdk-prod** (`471112828260`). Every other account
reaches it cross-account, which needs a grant on both sides: an identity
policy on the principal *and* the bucket policy's `CrossAccountReadWrite`
statement. Inside topia-sdk-prod the identity policy is enough.

`imports.tf` adopts the dev IRSA roles that already exist instead of
recreating them.

## How four accounts work from one workspace

Terrakube issues one web-identity JWT per job, and every account's
`terrakube-role` trusts `organization:topia-mgmt:workspace:*`. `providers.tf`
declares one aliased provider per account and only overrides `role_arn`.
Adding an account means adding a provider block *and* its resources.

## Bucket migration

`create_buckets` defaults to `false`. Merging this applies only the IAM side,
which works against the buckets where they are today, because a bucket ARN
does not include the account.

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

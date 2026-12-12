# deploy-role

A separate Terraform root that creates the IAM role `web-site-deploy`: the credential for every plan, apply and
deploy of this site (the main root in the repo top level, and `deploy.sh`).

## Why

The account (076479453187) is shared with the accounts team's staging and production stacks, and the everyday
credential used to be a shared admin IAM user. The role has only what the main root and `deploy.sh` need, plus a
permissions boundary that explicitly denies the accounts stacks' resources, all of IAM (except reading its own role),
KMS, Lambda, DynamoDB, Cognito and SES. The accounts stacks' roles, in turn, cannot touch ours.

It is its own root (state key `deploy-role/terraform.tfstate`), so the role never manages itself: it cannot change
its own policy, and nothing it does can widen it.

## Files

- `main.tf`: the role, its trust policy, the boundary `web-site-deploy-boundary`, the identity policy.
- `policies/allow.json.tftpl`: what the role may do. Used for the identity policy and as the boundary's allow part.
- `policies/deny.json.tftpl`: the explicit denies. In the boundary only.
- `variables.tf`: `deployer_user_arn` (no default), `require_mfa`, and three CloudFront IDs (see "CloudFront policy IDs").
- `outputs.tf`: `role_arn`, `boundary_arn`, and `aws_config_profile` (a profile snippet, not a secret).

## One-time apply (by the account admin)

The role cannot create itself, so this is run once with admin credentials (the existing admin user), not with the
role:

    cd deploy-role
    # the IAM user that may assume the role: put it in a local, gitignored terraform.tfvars
    echo 'deployer_user_arn = "arn:aws:iam::076479453187:user/<your-iam-user>"' > terraform.tfvars
    terraform init
    terraform validate
    terraform plan      # expect: 3 to add (boundary policy, role, role policy)
    terraform apply
    terraform output -raw aws_config_profile    # paste into ~/.aws/config

`terraform.tfvars` and `terraform.tfvars.example` are gitignored. Never put the user's ARN into a committed file.

MFA (DJE-377): `require_mfa` is true by default, so the trust policy requires `aws:MultiFactorAuthPresent`. The deploy
profile needs `mfa_serial`, or AssumeRole is refused. Add it to `~/.aws/config` (the apply's `aws_config_profile` output
does not print it; replace `<device-name>` with the name of the MFA device of your IAM user):

    [profile web-site-deploy]
    role_arn = arn:aws:iam::076479453187:role/web-site-deploy
    source_profile = default
    mfa_serial = arn:aws:iam::076479453187:mfa/<device-name>

Each deploy asks for one MFA code (the CLI prompts when it assumes the role); the session then lasts up to 1 h, so more
commands inside that hour ask again only after it expires. Rollback: set `require_mfa = false` in `terraform.tfvars`,
then apply.

## Using it

After the apply, the main root and `deploy.sh` run with the role's profile:

    export AWS_PROFILE=web-site-deploy
    aws sts get-caller-identity      # should show assumed-role/web-site-deploy
    terraform plan                   # in the repo top level
    ./deploy.sh --live

The role's session lasts up to one hour; the AWS CLI asks for an MFA code each time it assumes the role (see MFA above). `deploy.sh` sets `AWS_PROFILE=web-site-deploy` itself and
checks that it runs as the role; `DEPLOY_PROFILE=<profile>` overrides it for emergencies (see the top-level README).
The main root's own `terraform plan` still needs `AWS_PROFILE` exported by hand.

## Verify (read-only, run with admin credentials)

`simulate-principal-policy` evaluates the role's identity policy, its boundary and the explicit denies. It needs
admin credentials (the role itself has no IAM permission). Expected results are in the comments. All commands are
read-only.

    ROLE=arn:aws:iam::076479453187:role/web-site-deploy
    Q='EvaluationResults[].[EvalActionName,EvalResourceName,EvalDecision]'

Allowed on our resources:

    # allowed: bucket config, objects
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names s3:ListBucket s3:GetBucketPolicy s3:PutBucketPolicy s3:PutBucketWebsite s3:PutBucketPublicAccessBlock \
      --resource-arns arn:aws:s3:::static-site-inkhk3-org
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names s3:GetObject s3:PutObject s3:DeleteObject \
      --resource-arns arn:aws:s3:::static-site-inkhk3-org/index.html

    # allowed: our distribution; denied: any other distribution
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names cloudfront:GetDistribution cloudfront:UpdateDistribution cloudfront:CreateInvalidation cloudfront:GetInvalidation \
      --resource-arns arn:aws:cloudfront::076479453187:distribution/E2VZAEHG902MOO
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names cloudfront:GetDistribution cloudfront:UpdateDistribution cloudfront:CreateInvalidation \
      --resource-arns arn:aws:cloudfront::076479453187:distribution/EXAMPLEOTHER1

    # allowed: state, all three prefixes; denied: any other prefix
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names s3:GetObject s3:PutObject s3:DeleteObject \
      --resource-arns arn:aws:s3:::inkhk3-terraform-state-076479453187/inkhk3.org/terraform.tfstate \
                      arn:aws:s3:::inkhk3-terraform-state-076479453187/tf-state/terraform.tfstate.tflock \
                      arn:aws:s3:::inkhk3-terraform-state-076479453187/deploy-role/terraform.tfstate
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names s3:GetObject s3:PutObject \
      --resource-arns arn:aws:s3:::inkhk3-terraform-state-076479453187/staging/terraform.tfstate

    # allowed: our own role, read only; denied: writing it, and any other role
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names iam:GetRole iam:PutRolePolicy iam:AttachRolePolicy --resource-arns $ROLE
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names iam:GetRole iam:CreateRole iam:PassRole iam:CreateUser \
      --resource-arns arn:aws:iam::076479453187:role/acct-staging-api

Route 53. The record-name condition needs a context entry:

    # allowed: our names and an ACM validation name (underscore + 32 characters)
    for NAME in inkhk3.org www.inkhk3.org _0123456789abcdef0123456789abcdef.inkhk3.org; do
      aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
        --action-names route53:ChangeResourceRecordSets \
        --resource-arns arn:aws:route53:::hostedzone/Z08986072RU1QHKVLYN17 \
        --context-entries ContextKeyName=route53:ChangeResourceRecordSetsNormalizedRecordNames,ContextKeyType=stringList,ContextKeyValues=$NAME
    done
    # denied: the accounts stacks' names, and anything else
    for NAME in app.inkhk3.org app.staging.inkhk3.org mail.inkhk3.org; do
      aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
        --action-names route53:ChangeResourceRecordSets \
        --resource-arns arn:aws:route53:::hostedzone/Z08986072RU1QHKVLYN17 \
        --context-entries ContextKeyName=route53:ChangeResourceRecordSetsNormalizedRecordNames,ContextKeyType=stringList,ContextKeyValues=$NAME
    done
    # allowed: reads
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names route53:GetHostedZone route53:ListResourceRecordSets \
      --resource-arns arn:aws:route53:::hostedzone/Z08986072RU1QHKVLYN17

The name-based deny (acct-*, inkhk3-accounts-*, *-staging-*, *-production-*) covers S3 buckets only, because IAM can't
wildcard the service in an ARN. Every other resource this role can touch is addressed by ID (CloudFront, ACM, Route 53)
or is already denied by service (KMS, Lambda, DynamoDB, Cognito, SES). Every line below should say `explicitDeny` or
`implicitDeny`:

    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names s3:GetObject s3:PutObject s3:ListBucket \
      --resource-arns arn:aws:s3:::acct-staging-data arn:aws:s3:::inkhk3-accounts-production-state/x \
                      arn:aws:s3:::something-staging-bucket arn:aws:s3:::something-production-bucket/x
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names kms:Decrypt lambda:InvokeFunction dynamodb:GetItem cognito-idp:AdminGetUser ses:SendEmail \
      --resource-arns '*'
    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names sts:AssumeRole --resource-arns arn:aws:iam::076479453187:role/acct-staging-deploy

ACM and the trust check:

    aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
      --action-names acm:DescribeCertificate acm:ListTagsForCertificate \
      --resource-arns arn:aws:acm:us-east-1:076479453187:certificate/00000000-0000-0000-0000-000000000000
    AWS_PROFILE=web-site-deploy aws sts get-caller-identity   # the real AssumeRole check

## CloudFront policy IDs

CloudFront cache policies, response headers policies and origin access controls have no names in their ARNs and no
tags, so they are scoped by ID: the variables `cache_policy_id`, `response_headers_policy_id` and
`origin_access_control_id` default to the IDs the main root created (they are not secret). If the main root ever
recreates one of them, set the new ID in `terraform.tfvars` and apply again. The boundary is about 6050 characters
minified, against the 6144 limit of a managed policy; the policies carry no `Sid`s to save room.

## Limits of the scoping (what cannot be tighter)

- `cloudfront:ListDistributions`, `route53:ListHostedZonesByName` and `ListHostedZones`, and
  `acm:RequestCertificate` do not support resource-level scoping and are on `*`. They are read-only, except that
  `RequestCertificate` is limited by the condition `acm:DomainNames` to `inkhk3.org` and `*.inkhk3.org`.
- ACM certificates are scoped to the certificate ARNs of the account in us-east-1 and us-east-2, not to one
  certificate: the ARN contains a random ID that is not known in advance, and a certificate has no name. The main root
  declares the ACM provider in us-east-2 (`providers.tf`), while CloudFront requires us-east-1; both regions are
  allowed until that is settled.
- Route 53 records are limited by the record names in the request, not by the zone alone. The validation record name
  is `_` plus 32 characters (`_????????????????????????????????.inkhk3.org`). If ACM ever changes that format, the
  fallback is `_*.inkhk3.org`.
- Creating and deleting a CloudFront distribution is not allowed (it cannot be scoped to one ID); if the distribution
  ever has to be replaced, use the admin credentials.
- `s3:GetBucket*` is a read wildcard on the site bucket (the provider reads many bucket attributes on every plan).
- Writes to ACM (`UpdateCertificateOptions`, `DeleteCertificate`) are limited to the one certificate by `certificate_id`.
  Replacing the certificate is an admin apply, and afterwards `certificate_id` gets updated.

## Review (2026-11-29)

- Terraform state: the role reaches only the `inkhk3.org/*` keys; the boundary denies the `tf-state/*` and `deploy-role/*` keys and all bucket-level writes on the state bucket.
- ACM: write actions apply only to the one certificate (`certificate_id`); the other certificates are read only.
- Route 53: changes are limited to A, AAAA and CNAME records; the boundary denies MX, TXT, CAA, NS and the other types.

# djedworks

The Terraform root of **djedworks.com**: bucket `static-site-djedworks-com`, a CloudFront distribution (OAC, cache and
response-headers policies, a viewer-request function), an ACM certificate (apex and `www`, no wildcard) and the
Route 53 records. It reuses `../modules`, has its own state key (`djedworks.com/terraform.tfstate`) and shares nothing
with the inkhk3.org root. The hosted zone already exists and is only read.

## What it creates

- Records at the apex and `www`: A and AAAA (aliases to the distribution), the two ACM validation CNAMEs, and a CAA
  set at the apex: `0 issue "amazon.com"` and `0 issuewild ";"`.
- No MX, TXT, SPF, DMARC, NS or DS records (mail and DNSSEC belong to the owner and Proton), and no `app.`, `admin.`,
  `auth.`, `dl.` or `mail.` hosts (the accounts team's).
- `functions/viewer-request.js`: `www.djedworks.com` gets a 302 to `https://djedworks.com` + the same path and query
  string, with `cache-control: no-store`. Every other request passes through. The target host is a constant.
- HSTS starts at `max-age=300`, with no includeSubDomains and no preload (`hsts_max_age_sec`). **Raising it cannot be
  undone** for visitors who already saw the longer value; go 300, then 86400, then a year, one step per apply.

## Tests (offline, no AWS)

    node djedworks/tests/viewer-request.test.mjs
    djedworks/tests/check-no-inkhk3.sh
    cd djedworks && terraform init -backend=false && terraform validate -no-tests && terraform test
    cd djedworks-deploy-role && terraform init -backend=false && terraform test

`terraform test` uses mock providers. Plain `terraform validate` in `djedworks/` trips over the aliased provider in the route53 test file (a Terraform quirk with module runs), so use `-no-tests`; the tests themselves pass. Its route53 and cloudfront runs load the modules directly with the same inputs
as `main.tf` (assertions cannot look inside child modules), so keep them in step.

## First apply

Run one command at a time, each only after the owner's OK. Steps 1 and 3 need admin credentials (the role cannot
create itself or the distribution, certificate or zone records' first versions); nothing here uses a root account.
Replace the angle-bracket placeholders; never commit the IAM user ARN. Plan files go outside the repo and are deleted after the apply.

After step 1 the site is empty: visitors get an error until content is uploaded, and the deploy for djedworks.com is not written yet (`deploy.sh` still serves inkhk3.org only).

1. Admin applies `djedworks/`:

        cd djedworks
        terraform init
        terraform plan -out="$HOME/djedworks.tfplan"      # read it: new bucket, distribution, cert, policies, function, records; nothing else
        terraform apply "$HOME/djedworks.tfplan"
        rm "$HOME/djedworks.tfplan"

   The certificate validates through DNS, so the apply waits a few minutes. Expect no change to anything of inkhk3.org.

2. Put the outputs into the role's gitignored `terraform.tfvars` (the IDs are not secret, the user ARN is):

        cd ../djedworks-deploy-role
        terraform -chdir=../djedworks output            # copy the values below

   `terraform.tfvars`:

        deployer_user_arn          = "arn:aws:iam::076479453187:user/<your-iam-user>"
        distribution_id            = "<output distribution_id>"
        zone_id                    = "<output zone_id>"
        cache_policy_id            = "<output cache_policy_id>"
        response_headers_policy_id = "<output response_headers_policy_id>"
        origin_access_control_id   = "<output origin_access_control_id>"
        certificate_id             = "<output certificate_id>"

3. Admin applies the role:

        terraform init
        terraform plan -out="$HOME/djedworks-role.tfplan"      # expect: 3 to add (boundary policy, role, role policy) and no other change
        terraform apply "$HOME/djedworks-role.tfplan"
        rm "$HOME/djedworks-role.tfplan"
        terraform output boundary_chars     # must be at most 6144

4. Add the profile to `~/.aws/config`:

        terraform output -raw aws_config_profile

   Paste the printed `[profile web-djedworks-deploy]` block. Then `AWS_PROFILE=web-djedworks-deploy aws sts
   get-caller-identity` should show `assumed-role/web-djedworks-deploy`.

5. Verify with read-only `simulate-principal-policy` calls (admin credentials; they change nothing):

        ROLE=arn:aws:iam::076479453187:role/web-djedworks-deploy
        Q='EvaluationResults[].[EvalActionName,EvalResourceName,EvalDecision]'

   Allowed (expect `allowed`):

        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names s3:ListBucket s3:GetBucketPolicy s3:PutBucketPolicy --resource-arns arn:aws:s3:::static-site-djedworks-com
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names cloudfront:GetDistribution cloudfront:UpdateDistribution cloudfront:CreateInvalidation \
          --resource-arns arn:aws:cloudfront::076479453187:distribution/<distribution_id>
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names cloudfront:DescribeFunction cloudfront:GetFunction cloudfront:UpdateFunction cloudfront:PublishFunction \
          --resource-arns arn:aws:cloudfront::076479453187:function/djedworks-com-viewer-request
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names s3:GetObject s3:PutObject s3:DeleteObject \
          --resource-arns arn:aws:s3:::inkhk3-terraform-state-076479453187/djedworks.com/terraform.tfstate
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names route53:GetHostedZone route53:ListResourceRecordSets \
          --resource-arns arn:aws:route53:::hostedzone/<zone_id>

   Route 53 writes need a context entry. Allowed for `djedworks.com`, `www.djedworks.com` and
   `_0123456789abcdef0123456789abcdef.djedworks.com` (also `.www.djedworks.com`) with types A, AAAA, CNAME:

        for NAME in djedworks.com www.djedworks.com _0123456789abcdef0123456789abcdef.www.djedworks.com; do
          aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
            --action-names route53:ChangeResourceRecordSets --resource-arns arn:aws:route53:::hostedzone/<zone_id> \
            --context-entries ContextKeyName=route53:ChangeResourceRecordSetsNormalizedRecordNames,ContextKeyType=stringList,ContextKeyValues=$NAME \
                              ContextKeyName=route53:ChangeResourceRecordSetsRecordTypes,ContextKeyType=stringList,ContextKeyValues=A
        done

   Denied (expect `explicitDeny` or `implicitDeny`): other names, other types, the inkhk3.org resources, other state keys:

        for NAME in app.djedworks.com app.staging.inkhk3.org mail.djedworks.com; do
          aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
            --action-names route53:ChangeResourceRecordSets --resource-arns arn:aws:route53:::hostedzone/<zone_id> \
            --context-entries ContextKeyName=route53:ChangeResourceRecordSetsNormalizedRecordNames,ContextKeyType=stringList,ContextKeyValues=$NAME \
                              ContextKeyName=route53:ChangeResourceRecordSetsRecordTypes,ContextKeyType=stringList,ContextKeyValues=A
        done
        for TYPE in MX TXT CAA NS; do
          aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
            --action-names route53:ChangeResourceRecordSets --resource-arns arn:aws:route53:::hostedzone/<zone_id> \
            --context-entries ContextKeyName=route53:ChangeResourceRecordSetsNormalizedRecordNames,ContextKeyType=stringList,ContextKeyValues=djedworks.com \
                              ContextKeyName=route53:ChangeResourceRecordSetsRecordTypes,ContextKeyType=stringList,ContextKeyValues=$TYPE
        done
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names route53:ChangeResourceRecordSets route53:ListResourceRecordSets \
          --resource-arns arn:aws:route53:::hostedzone/Z08986072RU1QHKVLYN17
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names s3:GetObject s3:PutObject s3:ListBucket \
          --resource-arns arn:aws:s3:::static-site-inkhk3-org arn:aws:s3:::static-site-inkhk3-org/index.html
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names cloudfront:GetDistribution cloudfront:UpdateDistribution cloudfront:CreateInvalidation \
          --resource-arns arn:aws:cloudfront::076479453187:distribution/E2VZAEHG902MOO
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names s3:GetObject s3:PutObject \
          --resource-arns arn:aws:s3:::inkhk3-terraform-state-076479453187/inkhk3.org/terraform.tfstate \
                          arn:aws:s3:::inkhk3-terraform-state-076479453187/deploy-role/terraform.tfstate \
                          arn:aws:s3:::inkhk3-terraform-state-076479453187/djedworks-deploy-role/terraform.tfstate
        aws iam simulate-principal-policy --policy-source-arn $ROLE --query "$Q" --output text \
          --action-names cloudfront:CreateDistribution cloudfront:DeleteDistribution cloudfront:CreateFunction acm:RequestCertificate acm:DeleteCertificate \
          --resource-arns '*'

## What the role cannot do (admin work)

The role plans and updates; it cannot create or delete things. These need admin credentials: creating or replacing the
distribution, the certificate (changing its names replaces it, then update `certificate_id` in the role's
`terraform.tfvars` and apply the role), the bucket, the cache, headers and origin policies, or the function; any CAA,
MX, TXT, NS or other non-A/AAAA/CNAME record; and anything about the role itself. After a replacement of one of the
IDs, the role's variables and policy are updated by an admin apply of `djedworks-deploy-role/`.

## Rollback

Nothing of inkhk3.org depends on this root, so every step can be undone without touching it.

- Before step 3 (role): `cd djedworks && terraform destroy` removes the site (empty the bucket first if it holds
  objects; the owner decides). The zone, its NS and SOA records stay: they are not managed here.
- After step 3: first `cd djedworks-deploy-role && terraform destroy`, then remove the profile from `~/.aws/config`.
- A bad function: `terraform apply` with the previous `functions/viewer-request.js`, or remove
  `viewer_request_function_arn` from the module call and apply; the function is not needed for the site to serve.
- A bad record: remove it in `main.tf` and apply.
- The one step that does not roll back is HSTS: a visitor's browser keeps the longest value it saw.

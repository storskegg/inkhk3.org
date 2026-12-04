# djedworks

The Terraform root of **djedworks.com**: bucket `static-site-djedworks-com`, a CloudFront distribution (OAC, cache and
response-headers policies, a viewer-request function), an ACM certificate (apex and `www`, no wildcard) and the
Route 53 records. It reuses `../modules`, has its own state key (`djedworks.com/terraform.tfstate`) and shares nothing
with the inkhk3.org root. The hosted zone already exists and is only read.

## What it creates

- Records at the apex and `www`: A and AAAA (aliases to the distribution), the two ACM validation CNAMEs, and a CAA
  set at the apex: `0 issue "amazon.com"` and `0 issuewild ";"`.
- `mail.tf`: the owner's six Proton records (apex TXT with SPF and the verification value, apex MX, three DKIM CNAMEs,
  `_dmarc` TXT), values as live on 2026-12-04, each with `prevent_destroy` and an `import` block. Never change them
  here without the owner. Otherwise no MX, TXT, SPF, DMARC, NS or DS records (the zone's NS/SOA are not
  managed here; DNSSEC is `dnssec.tf`, staged by commit, see "DNSSEC"), and no `app.`, `admin.`, `auth.`, `dl.` or `mail.` hosts (the accounts team's).
- `functions/viewer-request.js`: `www.djedworks.com` gets a 302 to `https://djedworks.com` + the same path and query
  string, with `cache-control: no-store`. Every other request passes through. The target host is a constant.
- HSTS starts at `max-age=300`, with no includeSubDomains and no preload (`hsts_max_age_sec`). **Raising it cannot be
  undone** for visitors who already saw the longer value; go 300, then 86400, then a year, one step per apply.

## Tests (offline, no AWS)

    node djedworks/tests/viewer-request.test.mjs
    djedworks/tests/deploy.test.sh
    djedworks/tests/check-no-inkhk3.sh
    cd djedworks && terraform init -backend=false && terraform validate -no-tests && terraform test
    cd djedworks-deploy-role && terraform init -backend=false && terraform test

`terraform test` uses mock providers. Plain `terraform validate` in `djedworks/` trips over the aliased provider in the route53 test file (a Terraform quirk with module runs), so use `-no-tests`; the tests themselves pass. Its route53 and cloudfront runs load the modules directly with the same inputs
as `main.tf` (assertions cannot look inside child modules), so keep them in step.

## First apply

Run one command at a time, each only after the owner's OK. Steps 1 and 3 need admin credentials (the role cannot
create itself or the distribution, certificate or zone records' first versions); nothing here uses a root account.
Replace the angle-bracket placeholders; never commit the IAM user ARN. Plan files go outside the repo and are deleted after the apply.

After step 1 the site is empty: visitors get an error until the first deploy (see "Deploy" below). The root `deploy.sh` serves inkhk3.org only; never use it here.

1. Admin applies `djedworks/`:

        cd djedworks
        terraform init
        terraform plan -out="$HOME/djedworks.tfplan"      # read it: new bucket, distribution, cert, policies, function, records; nothing else
        terraform apply "$HOME/djedworks.tfplan"
        rm "$HOME/djedworks.tfplan"

   The plan must also show "6 to import, 0 to add/change/destroy" for the six `mail_*` records of `mail.tf` (they exist
   already; the apply only brings them into state). Any add, change or destroy on them: stop.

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

## DNSSEC

`dnssec.tf`, in two stages, each its own reviewed commit that flips a variable's default (never `-var` flags: a later
apply that forgot them would plan to remove the DS and the alias and then fail on `prevent_destroy` for the key, KSK
and signing). Both defaults start `false`. `dnssec_ds_at_registrar = true` without `dnssec_signing = true` fails the
plan (validation and precondition): never a DS before the zone is signed. All of it is admin work (the deploy role
cannot touch KMS or the registrar). Plans and applies are the owner's, one command at a time, with no `-var`.
Resources: a KMS key in us-east-1 (`ECC_NIST_P256`, `SIGN_VERIFY`, alias `alias/djedworks-com-dnssec`), the
key-signing key `djedworks_com_ksk`, zone signing, and the DS record; all have `prevent_destroy` except the alias and
the DS.

1. The site's first apply (above).
2. Stage 1: commit `dnssec_signing` default `true`, review, then plan and apply (key, KSK, signing; no DS).
3. Check the zone signs: `dig +dnssec djedworks.com SOA @<one of the zone's name servers>` shows an RRSIG, and
   `aws route53 get-dnssec --hosted-zone-id Z01311483TV1YAKLL9B3O` shows `SIGNING` and the KSK `ACTIVE`. Then wait at
   least the zone's longest TTL (NS: 172800 s = 2 days).
4. Stage 2: commit `dnssec_ds_at_registrar` default `true`, review, then plan and apply (the DS at the registrar).
5. Check with `dig +dnssec djedworks.com A @<a validating resolver>` (flag `ad` set) and an online DNSSEC analyser.

**Status (2026-12-04):** stages 1 and 2 are done; djedworks.com validates (AD). **The DS record is not in Terraform:**
provider 6.27 cannot read its signing attributes back, and an import planned to destroy and re-create it. `dnssec.tf`
has a `removed` block (destroy = false), so no plan touches it. Registrar key Id `257-3-13-HWq2…Mmg==`, key tag 24978,
algorithm 13, digest type 2. **Monthly update:** with provider 6.73, add an import block for `ds[0]` again and accept it
only if a plan shows 1 to import and 0 to add, change or destroy. Until then, the DS is changed or removed only at the
registrar (Route 53 Domains), in the rollback order below.

Rollback, in this order: remove the DS at the registrar (Route 53 Domains, by hand, while it is unmanaged; later a commit setting `dnssec_ds_at_registrar` back to `false` and an apply); wait for
the parent DS TTL (com: 1 day) plus a margin; only later a commit setting `dnssec_signing` to `false` with
`prevent_destroy` lifted deliberately in `dnssec.tf`, then apply. Disabling signing while the DS is still published
breaks resolution for validating resolvers. The KMS key then waits 30 days to be deleted.

## Deploy

`djedworks/site/` is a plain holding page (HTML and one CSS file, no build step, `noindex`). `djedworks/deploy.sh` is a
separate script from the inkhk3.org one:

    djedworks/deploy.sh                 # dry run: all checks and reads, nothing changed; prints the manifest
    djedworks/deploy.sh --live <hash>   # publish exactly the upload set with that manifest hash

The dry run prints the manifest (sorted `<sha256>  <key>` lines for every file to upload), its hash (the sha256 of
those lines), and last the exact `djedworks/deploy.sh --live <hash>` command. `--live` needs that 64-hex-digit hash and
nothing else (anything else exits 2 before any aws call); if the upload set no longer has that hash it refuses before
any upload and prints both hashes. The manifest is re-checked from the temp dir right before the first upload and after
the last one; a change stops the run (after the last upload, with no invalidation and no deletion).

Bucket, alias and role are constants in the script (no environment or argument override; every inherited `AWS_*` variable is cleared, so endpoint, config-file, region and credential variables cannot redirect it, and only `AWS_PROFILE`, `AWS_PAGER` and `AWS_IGNORE_CONFIGURED_ENDPOINT_URLS=true` are set), and it runs only as profile
`web-djedworks-deploy` (account 076479453187, role `web-djedworks-deploy`). Before anything is uploaded, in the dry run
too, it checks that exactly one distribution has the alias `djedworks.com`, that its aliases are exactly `djedworks.com`
and `www.djedworks.com`, and that its single origin is the djedworks bucket. The upload set is copied to a temp dir and
refused if it holds files other than `.html` and `.css`, dotfiles, symlinks, `{{`/`}}`, `[PROVIDER]`, `[WORDING`, the
words LLC or inkhk3, no `index.html`, or no `noindex` meta (`REQUIRE_NOINDEX` in the script; lift it when the real site
should be indexed). Live order: assets, `index.html` last (content type and `max-age=300` on each), invalidate `/*` and
wait, then delete stale keys, which are listed first; more than 20 is refused (before any upload and again before the
delete). After the invalidation completes, and before any stale key is deleted, the live run fetches `/` and every key from
`https://djedworks.com` with `curl -q` (no redirects followed, no inherited proxy or curl settings, identity encoding,
timeouts, two retries) and compares sha256 with the manifest. A non-200 status, a redirect, a curl error or a different
hash prints each bad key, "LIVE CHECK FAILED", exits non-zero and deletes nothing; success prints one line with the count
and the hash. The dry run makes no mutating call and runs no curl.

AWS calls it makes: `sts get-caller-identity`, `cloudfront list-distributions`, `s3api list-objects-v2`, `s3 cp`,
`cloudfront create-invalidation`, `cloudfront wait invalidation-completed`, `s3api delete-object`; all are inside the
role's policy. `tests/deploy.test.sh` runs it against `tests/fake-aws.sh` and `tests/fake-curl.sh` (no AWS, no network).

## What the role cannot do (admin work)

The role plans and updates; it cannot create or delete things. These need admin credentials: creating or replacing the
distribution, the certificate (changing its names replaces it, then update `certificate_id` in the role's
`terraform.tfvars` and apply the role), the bucket, the cache, headers and origin policies, or the function; any CAA,
MX, TXT, NS or other non-A/AAAA/CNAME record (so later plans as the deploy role need the six `mail.tf` records
unchanged: it cannot write MX/TXT); and anything about the role itself. After a replacement of one of the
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

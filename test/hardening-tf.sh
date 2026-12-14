#!/usr/bin/env bash
# Greps the Terraform for the DJE-535 hardening so it cannot drift silently. Offline: no terraform, no aws.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
fail=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "FAIL - $1"; fail=1; fi; }
check "CAA: issue amazon.com" 'grep -Fq "0 issue \\\"amazon.com\\\"" main.tf'
check "CAA: issuewild none" 'grep -Fq "0 issuewild \\\";\\\"" main.tf'
check "route53 module gets caa_records" 'grep -Eq "^ *caa_records *=" main.tf'
check "certificate names: www only" 'grep -Eq "certificate_sans *= *\[\"www\.\\$\{local\.r53_domain_name\}\"\]" main.tf'
check "no wildcard SAN set in main.tf" '! grep -Eq "certificate_sans.*\*\." main.tf'
check "CSP base-uri none" 'grep -Fq "base-uri '"'"'none'"'"';" modules/cloudfront/main.tf'
check "CSP form-action none" 'grep -Fq "form-action '"'"'none'"'"';" modules/cloudfront/main.tf'
check "CSP object-src none" 'grep -Fq "object-src '"'"'none'"'"';" modules/cloudfront/main.tf'
check "CSP frame-ancestors none" 'grep -Fq "frame-ancestors '"'"'none'"'"'" modules/cloudfront/main.tf'
check "CSP keeps inline styles" 'grep -Fq "style-src '"'"'self'"'"' '"'"'unsafe-inline'"'"'" modules/cloudfront/main.tf'
check "referrer policy block" 'grep -Fq "referrer_policy = \"strict-origin-when-cross-origin\"" modules/cloudfront/main.tf'
check "bucket versioning enabled" 'grep -q "resource \"aws_s3_bucket_versioning\"" modules/S3/main.tf && grep -Eq "status *= *\"Enabled\"" modules/S3/main.tf'
check "lifecycle: noncurrent versions expire after 30 days" 'grep -q "resource \"aws_s3_bucket_lifecycle_configuration\"" modules/S3/main.tf && grep -Eq "noncurrent_days *= *30" modules/S3/main.tf'
check "certificate: create_before_destroy" 'grep -A12 "resource \"aws_acm_certificate\" \"cert\"" modules/route53/main.tf | grep -Eq "create_before_destroy *= *true"'
check "lifecycle: expired delete markers removed" 'grep -Eq "expired_object_delete_marker *= *true" modules/S3/main.tf'
check "lifecycle: incomplete multipart uploads aborted after 7 days" 'grep -Eq "days_after_initiation *= *7" modules/S3/main.tf'
exit $fail

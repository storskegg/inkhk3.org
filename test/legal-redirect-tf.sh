#!/usr/bin/env bash
# Greps the Terraform for the legal-redirect CloudFront Function and its wiring, so it cannot drift silently.
# Offline: no terraform, no aws.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
fail=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "FAIL - $1"; fail=1; fi; }
check "function resource exists" 'grep -q "resource \"aws_cloudfront_function\" \"legal_redirect\"" redirects.tf'
check "function name" 'grep -q "name *= \"inkhk3-org-legal-redirect\"" redirects.tf'
check "runtime cloudfront-js-2.0" 'grep -q "runtime *= \"cloudfront-js-2.0\"" redirects.tf'
check "publish = true" 'grep -Eq "publish *= true" redirects.tf'
check "code from functions/legal-redirect.js" 'grep -q "code *= file(\"\${path.module}/functions/legal-redirect.js\")" redirects.tf'
check "function file exists" '[[ -s functions/legal-redirect.js ]]'
check "module wiring" 'grep -Eq "viewer_request_function_arn *= aws_cloudfront_function.legal_redirect.arn" main.tf'
exit $fail

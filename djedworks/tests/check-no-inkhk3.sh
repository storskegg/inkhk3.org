#!/usr/bin/env bash
# Guard for djedworks/: no MX/TXT/NS/SPF/DS/SOA/SRV records, no hosted zone resource, no wildcard certificate name,
# and no mention of inkhk3.org outside comments (the shared state bucket "inkhk3-terraform-state-..." has no dot-org).
# Also checks the literals the *.tftest.hcl files mirror from main.tf. Offline; needs only grep and sed.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
fail=0
bad() { echo "FAIL - $1"; fail=1; }
ok() { echo "ok   - $1"; }

# code only: drop whole-line comments and trailing # / // comments (none of our strings contains those)
strip() { sed -E -e 's/^[[:space:]]*(#|\/\/).*$//' -e 's/[[:space:]]+(#|\/\/).*$//' "$@"; }
FILES=$(ls ./*.tf functions/*.js 2>/dev/null)

hits=$(strip $FILES | grep -n -i 'inkhk3\.org' || true)
[[ -z "$hits" ]] && ok "no inkhk3.org outside comments" || { bad "inkhk3.org in code"; echo "$hits"; }

hits=$(strip ./*.tf | grep -n -E '"(MX|TXT|NS|SPF|DS|SOA|SRV|HTTPS|SVCB)"' || true)
[[ -z "$hits" ]] && ok "no MX/TXT/NS/SPF/DS/SOA/SRV/HTTPS/SVCB record types" || { bad "forbidden record type"; echo "$hits"; }

hits=$(strip ./*.tf | grep -n -E 'resource +"aws_route53_(zone|hosted_zone_dnssec|key_signing_key)"' || true)
[[ -z "$hits" ]] && ok "no zone or DNSSEC resource" || { bad "zone resource"; echo "$hits"; }

hits=$(strip ./*.tf | grep -n -E '"\*\.' || true)
[[ -z "$hits" ]] && ok "no wildcard name" || { bad "wildcard name"; echo "$hits"; }

hits=$(strip ./*.tf | grep -n -i -E '(app|admin|auth|dl|mail)\.' | grep -v -E 'amazon\.com|amazonaws\.com' || true)
[[ -z "$hits" ]] && ok "no app./admin./auth./dl./mail. hosts" || { bad "service host"; echo "$hits"; }

# the holding page: no inkhk3, no LLC, no links, no inline style or script (wording is not approved)
hits=$(grep -r -n -i -E 'inkhk3|\bllc\b|https?://|<script|style=|<style|<a ' site || true)
[[ -z "$hits" ]] && ok "site/ has no inkhk3, LLC, link, inline style or script" || { bad "site/ content"; echo "$hits"; }

# MX/TXT also must not appear in the tests (they only assert the allowed types)
for lit in '0 issue \\"amazon.com\\"' '0 issuewild \\";\\"' 'hsts_include_subdomains = false' 'hsts_preload            = false' 'certificate_sans    = \["www.\$\{local.domain_name\}"\]' 'enable_ipv6_aliases = true'; do
  grep -q -E -- "$lit" main.tf && ok "main.tf has: $lit" || bad "main.tf lacks: $lit"
done
grep -q -E 'default += 300' variables.tf && ok "HSTS default 300" || bad "HSTS default is not 300"

[[ $fail == 0 ]] && echo "all checks passed" || { echo "CHECKS FAILED"; exit 1; }

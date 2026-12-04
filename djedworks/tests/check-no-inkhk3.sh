#!/usr/bin/env bash
# Guard for djedworks/: MX/TXT only in mail.tf, DNSSEC/DS/KMS only in dnssec.tf (the user's Proton records, pinned below); no NS/SPF/DS/SOA/SRV records, no hosted zone resource, no wildcard certificate name,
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
NOMAIL=$(ls ./*.tf | grep -v -x './mail.tf' | grep -v -x './dnssec.tf')

hits=$(strip $FILES | grep -n -i 'inkhk3\.org' || true)
[[ -z "$hits" ]] && ok "no inkhk3.org outside comments" || { bad "inkhk3.org in code"; echo "$hits"; }

hits=$(strip $NOMAIL | grep -n -E '"(MX|TXT|NS|SPF|DS|SOA|SRV|HTTPS|SVCB)"' || true)
[[ -z "$hits" ]] && ok "no MX/TXT/NS/SPF/DS/SOA/SRV/HTTPS/SVCB record types outside mail.tf" || { bad "forbidden record type"; echo "$hits"; }

hits=$(strip ./*.tf | grep -n -E 'resource +"aws_route53_zone"' || true)
[[ -z "$hits" ]] && ok "no hosted zone resource" || { bad "zone resource"; echo "$hits"; }

# DNSSEC/DS resources only in dnssec.tf, staged by two variables (DS default true only if signing default true), with validation and the DS precondition
NODNSSEC=$(ls ./*.tf | grep -v -x './dnssec.tf')
hits=$(strip $NODNSSEC | grep -n -E 'resource +"aws_(route53_hosted_zone_dnssec|route53_key_signing_key|route53domains_delegation_signer_record|kms_[a-z_]+)"' || true)
[[ -z "$hits" ]] && ok "no DNSSEC/DS/KMS resource outside dnssec.tf" || { bad "DNSSEC resource outside dnssec.tf"; echo "$hits"; }
if [[ -f dnssec.tf ]]; then
  d=$(strip dnssec.tf)
  dflt() { awk -v v="variable \"$1\"" 'index($0, v) {f=1} f && /default/ {print $NF; exit}' <<<"$d"; }
  sig=$(dflt dnssec_signing); ds=$(dflt dnssec_ds_at_registrar)
  [[ ( "$sig" == true || "$sig" == false ) && ( "$ds" == true || "$ds" == false ) ]] && ok "dnssec.tf: both variables have a bool default" || bad "dnssec.tf: variable default missing"
  [[ "$ds" != true || "$sig" == true ]] && ok "dnssec.tf: DS default true implies signing default true" || bad "dnssec.tf: DS default true while signing default is not true"
  grep -q 'var.dnssec_signing' <<<"$d" && grep -q -E 'validation +\{' <<<"$d" && ok "dnssec.tf: variable validation exists" || bad "dnssec.tf: validation missing"
  ! grep -q -E 'resource +"aws_route53domains_delegation_signer_record"' <<<"$d" && ok "dnssec.tf: the DS is not managed (6.27 would replace it)" || bad "dnssec.tf: a DS resource is back; see the removed block"
  grep -q -E 'removed +\{' <<<"$d" && grep -A4 -E 'removed +\{' <<<"$d" | grep -q 'destroy *= *false' && ok "dnssec.tf: removed block keeps the DS (destroy = false)" || bad "dnssec.tf: removed block with destroy = false missing"
  grep -q -E 'prevent_destroy += true' <<<"$d" && ok "dnssec.tf: prevent_destroy" || bad "dnssec.tf: prevent_destroy missing"
else
  bad "dnssec.tf is missing"
fi

hits=$(strip ./*.tf | grep -n -E '"\*\.' || true)
[[ -z "$hits" ]] && ok "no wildcard name" || { bad "wildcard name"; echo "$hits"; }

hits=$(strip $NOMAIL | grep -n -i -E '(app|admin|auth|dl|mail)\.' | grep -v -E 'amazon\.com|amazonaws\.com' || true)
[[ -z "$hits" ]] && ok "no app./admin./auth./dl./mail. hosts" || { bad "service host"; echo "$hits"; }

# mail.tf: the six Proton records, exactly; no NS/SOA record anywhere (this root or the modules it uses)
if [[ -f mail.tf ]]; then
  mail=$(strip mail.tf)
  for v in 'v=spf1 include:_spf.protonmail.ch ~all' \
    'protonmail-verification=a88349c7b5d4a9e8aaa8128856d814681d72a67e' \
    '10 mail.protonmail.ch' '20 mailsec.protonmail.ch' \
    'protonmail.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch.' \
    'protonmail2.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch.' \
    'protonmail3.domainkey.dt47ggsszzh7srdc6qlntlb37xc3gyzzklv7mapmbdjp3w2hachaa.domains.proton.ch.' \
    'v=DMARC1; p=quarantine'; do
    grep -q -F -- "\"$v\"" <<<"$mail" && ok "mail.tf has: $v" || bad "mail.tf lacks: $v"
  done
  n=$(grep -c -E 'resource +"aws_route53_record"' <<<"$mail" || true)
  p=$(grep -c -E 'prevent_destroy += true' <<<"$mail" || true)
  [[ "$n" == 6 && "$p" == 6 ]] && ok "mail.tf: 6 records, 6 prevent_destroy" || bad "mail.tf: $n records, $p prevent_destroy (want 6 and 6)"
  i=$(grep -c -E '^import +\{' <<<"$mail" || true)
  [[ "$i" == 6 ]] && ok "mail.tf: 6 import blocks" || bad "mail.tf: $i import blocks (want 6)"
else
  bad "mail.tf is missing"
fi
hits=$(strip ./*.tf $(find ../modules -name '*.tf' 2>/dev/null) | grep -n -E '"(NS|SOA)"' || true)
[[ -z "$hits" ]] && ok "no NS/SOA record anywhere" || { bad "NS/SOA record"; echo "$hits"; }

# the holding page: no inkhk3, no LLC, no links, no inline style or script (wording is not approved)
hits=$(grep -r -n -i -E 'inkhk3|\bllc\b|https?://|<script|style=|<style|<a ' site || true)
[[ -z "$hits" ]] && ok "site/ has no inkhk3, LLC, link, inline style or script" || { bad "site/ content"; echo "$hits"; }

# MX/TXT also must not appear in the tests (they only assert the allowed types)
for lit in '0 issue \\"amazon.com\\"' '0 issuewild \\";\\"' 'hsts_include_subdomains = false' 'hsts_preload            = false' 'certificate_sans    = \["www.\$\{local.domain_name\}"\]' 'enable_ipv6_aliases = true'; do
  grep -q -E -- "$lit" main.tf && ok "main.tf has: $lit" || bad "main.tf lacks: $lit"
done
grep -q -E 'default += 300' variables.tf && ok "HSTS default 300" || bad "HSTS default is not 300"

[[ $fail == 0 ]] && echo "all checks passed" || { echo "CHECKS FAILED"; exit 1; }

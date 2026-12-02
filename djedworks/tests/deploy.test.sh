#!/usr/bin/env bash
# Tests djedworks/deploy.sh against a fake aws (tests/fake-aws.sh). The fake is first on PATH and the real aws is not on
# PATH at all; AWS_* is unset and HOME is a temp dir. No AWS, no network. Works with macOS bash 3.2.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DJ="$(dirname "$HERE")"
T="$(mktemp -d "${TMPDIR:-/tmp}/djedworks-test.XXXXXX")"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/home" "$T/tmp"
cp "$HERE/fake-aws.sh" "$T/bin/aws"; chmod +x "$T/bin/aws"
unset $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p') 2>/dev/null || true
export TMPDIR="$T/tmp" HOME="$T/home" PATH="$T/bin:/usr/bin:/bin" FAKE_AWS_LOG="$T/log"
[[ "$(command -v aws)" == "$T/bin/aws" ]] || { echo "FAIL - fake aws is not first on PATH"; exit 1; }

fail=0; pass=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

W=""
fresh() {  # fresh copy of deploy.sh + site in a temp tree; clears the log and the FAKE_* variables
  W="$T/w$RANDOM$RANDOM"; mkdir -p "$W"
  cp "$DJ/deploy.sh" "$W/deploy.sh"; cp -R "$DJ/site" "$W/site"
  : > "$FAKE_AWS_LOG"
  unset $(env | sed -n 's/^\(FAKE_[A-Za-z0-9_]*\)=.*/\1/p' | grep -v '^FAKE_AWS_LOG$') 2>/dev/null || true
}
run() { OUT="$("$W/deploy.sh" "$@" 2>&1)"; RC=$?; }
calls() { sed 's/^[^:]*:: aws //' "$FAKE_AWS_LOG"; }
ncalls() { calls | grep -c -E -- "$1" || true; }
refused() {  # refused NAME  (needs RC and OUT from run)
  check "$1 refused (exit 1)" '[[ $RC -eq 1 ]]'
}

# --- the site itself
check "site has index.html and style.css only" '[[ "$(cd "$DJ/site" && find . -type f | LC_ALL=C sort | tr "\n" " ")" == "./index.html ./style.css " ]]'
check "site: no inline style, script, or external request" '! grep -q -i -E "<script|style=|<style|https?://|//cdn" "$DJ/site/index.html" "$DJ/site/style.css"'
check "site: noindex, viewport, lang en, title" 'grep -q "name=\"robots\" content=\"noindex\"" "$DJ/site/index.html" && grep -q "name=\"viewport\"" "$DJ/site/index.html" && grep -q "<html lang=\"en\">" "$DJ/site/index.html" && grep -q "<title>Djed Works</title>" "$DJ/site/index.html"'
check "site: prefers-color-scheme" 'grep -q "prefers-color-scheme: dark" "$DJ/site/style.css"'

# --- arguments
fresh; run --bogus;       check "unknown argument: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run --live extra;  check "extra argument: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run --dry-run;     check "--dry-run is not an argument: exit 2" '[[ $RC -eq 2 ]]'

# --- dry run
fresh; export FAKE_BUCKET_KEYS="index.html old.css"; run
check "dry run succeeds" '[[ $RC -eq 0 ]]'
check "dry run makes no mutating call" '[[ "$(ncalls "^(s3 (cp|sync|rm|mv)|s3api (put|delete)|cloudfront (create|update|delete|wait))")" -eq 0 ]]'
check "dry run lists the stale key and would-uploads" 'grep -q "s3://static-site-djedworks-com/old.css" <<< "$OUT" && grep -q "would upload: index.html" <<< "$OUT"'
check "dry run does the identity and distribution reads" '[[ "$(ncalls "sts get-caller-identity")" -eq 1 && "$(ncalls "cloudfront list-distributions")" -ge 3 ]]'
check "every call ran under the djedworks profile" '! grep -v "^AWS_PROFILE=web-djedworks-deploy ::" "$FAKE_AWS_LOG" | grep -q .'

# --- live order
fresh; export FAKE_BUCKET_KEYS="index.html style.css old.css"; run --live
check "live succeeds" '[[ $RC -eq 0 ]]'
check "live: the only calls are the expected ones" '! calls | grep -v -E "^(configure list-profiles|sts get-caller-identity|cloudfront list-distributions|cloudfront create-invalidation|cloudfront wait|s3 cp|s3api list-objects-v2|s3api delete-object)" | grep -q .'
SEQ="$(calls | grep -E '^(s3 cp|cloudfront create|cloudfront wait|s3api delete)' | sed -E 's#^s3 cp [^ ]*/([^ /]+) .*#cp \1#; s#^cloudfront create.*#invalidate#; s#^cloudfront wait.*#wait#; s#^s3api delete-object.*--key ([^ ]+).*#delete \1#' | tr '\n' ',')"
check "live order is cp style.css, cp index.html, invalidate, wait, delete old.css" '[[ "$SEQ" == "cp style.css,cp index.html,invalidate,wait,delete old.css," ]]'
check "uploads carry content type and cache-control" '[[ "$(ncalls "^s3 cp .*--content-type text/(html|css); charset=utf-8 --cache-control public, max-age=300")" -eq 2 ]]'
check "live prints check commands but fetches nothing" 'grep -q "curl -sI https://djedworks.com/" <<< "$OUT"'

# --- identity
fresh; export FAKE_ARN="arn:aws:sts::076479453187:assumed-role/web-site-deploy/x"; run --live
refused "wrong role"; check "wrong role: nothing after the identity check" '[[ "$(ncalls "^(s3|cloudfront)")" -eq 0 ]]'
fresh; export FAKE_ACCOUNT=111111111111; run --live
refused "wrong account (Account field)"; check "wrong account: no s3/cloudfront call" '[[ "$(ncalls "^(s3|cloudfront)")" -eq 0 ]]'
fresh; export FAKE_ARN="arn:aws:sts::111111111111:assumed-role/web-djedworks-deploy/x"; run --live
refused "wrong account (ARN)"
fresh; export FAKE_ARN="arn:aws:iam::076479453187:user/someone"; run --live
refused "an IAM user instead of the role"
fresh; export FAKE_ARN="arn:aws:sts::076479453187:assumed-role/web-djedworks-deploy-x/y"; run --live
refused "a role whose name only starts with the right one"

# --- environment is ignored
fresh; export BUCKET=static-site-inkhk3-org ALIAS=inkhk3.org DEPLOY_PROFILE=web-site-deploy AWS_PROFILE=web-site-deploy ROLE_NAME=web-site-deploy PROFILE=default
run --live
unset BUCKET ALIAS DEPLOY_PROFILE AWS_PROFILE ROLE_NAME PROFILE
check "BUCKET/ALIAS/DEPLOY_PROFILE/AWS_PROFILE ignored: live succeeds" '[[ $RC -eq 0 ]]'
check "env: every call under web-djedworks-deploy" '! grep -v "^AWS_PROFILE=web-djedworks-deploy ::" "$FAKE_AWS_LOG" | grep -q .'
check "env: only the djedworks bucket is named" '! calls | grep -E "s3://|--bucket" | grep -v "static-site-djedworks-com" | grep -q .'
check "env: distribution lookup uses djedworks.com" '[[ "$(ncalls "contains\(Aliases.Items, .djedworks.com.\)")" -eq 1 ]]'

# --- hostile inherited AWS_* variables never reach aws
hostile() {
  export AWS_ENDPOINT_URL=http://evil.example AWS_ENDPOINT_URL_S3=http://evil.example AWS_ENDPOINT_URL_CLOUDFRONT=http://evil.example \
    AWS_ENDPOINT_URL_STS=http://evil.example AWS_CONFIG_FILE=/evil/config AWS_SHARED_CREDENTIALS_FILE=/evil/creds \
    AWS_CA_BUNDLE=/evil/ca.pem AWS_REGION=eu-west-9 AWS_DEFAULT_REGION=eu-west-9 AWS_ROLE_ARN=arn:aws:iam::1:role/evil \
    AWS_WEB_IDENTITY_TOKEN_FILE=/evil/token AWS_CONTAINER_CREDENTIALS_FULL_URI=http://evil.example AWS_CONTAINER_CREDENTIALS_RELATIVE_URI=/evil \
    AWS_USE_FIPS_ENDPOINT=true AWS_USE_DUALSTACK_ENDPOINT=true AWS_ACCESS_KEY_ID=AKIAEVIL AWS_SECRET_ACCESS_KEY=evil \
    AWS_SESSION_TOKEN=evil AWS_DEFAULT_PROFILE=evil AWS_PROFILE=evil AWS_PAGER=less AWS_IGNORE_CONFIGURED_ENDPOINT_URLS=false
}
fresh; rm -f "$FAKE_AWS_LOG.env"; hostile; run; unset $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p')
check "hostile AWS_* (dry run): succeeds" '[[ $RC -eq 0 ]]'
check "hostile AWS_* (dry run): aws saw only PROFILE, PAGER, IGNORE_CONFIGURED_ENDPOINT_URLS" '[[ "$(sort -u "$FAKE_AWS_LOG.env" | grep . )" == "ENVNAMES: AWS_IGNORE_CONFIGURED_ENDPOINT_URLS AWS_PAGER AWS_PROFILE " ]]'
check "hostile AWS_* (dry run): profile and endpoint-ignore values forced" '! grep -v "^AWS_PROFILE=web-djedworks-deploy ::" "$FAKE_AWS_LOG" | grep -q .'
fresh; rm -f "$FAKE_AWS_LOG.env"; hostile; run --live; unset $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p')
check "hostile AWS_* (live): succeeds" '[[ $RC -eq 0 ]]'
check "hostile AWS_* (live): aws saw only PROFILE, PAGER, IGNORE_CONFIGURED_ENDPOINT_URLS" '[[ "$(sort -u "$FAKE_AWS_LOG.env" | grep . )" == "ENVNAMES: AWS_IGNORE_CONFIGURED_ENDPOINT_URLS AWS_PAGER AWS_PROFILE " ]]'

# --- profile missing, credentials failing, wrong identity: hostile environment, no s3/cloudfront call, no default fallback
for mode in noprofile stsfail otheridentity; do
  fresh; hostile
  case "$mode" in
    noprofile) export FAKE_PROFILES="default other" ;;
    stsfail) export FAKE_STS_FAIL=1 ;;
    otheridentity) export FAKE_ARN="arn:aws:sts::076479453187:assumed-role/other-role/evil" ;;
  esac
  run --live; unset $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p')
  refused "hostile env, $mode"
  check "hostile env, $mode: no s3 or cloudfront call" '[[ "$(ncalls "^(s3|cloudfront)")" -eq 0 ]]'
  check "hostile env, $mode: every call used profile web-djedworks-deploy, never default" '! grep -v "^AWS_PROFILE=web-djedworks-deploy ::" "$FAKE_AWS_LOG" | grep -q .'
done
fresh; export FAKE_PROFILES="default other"; run; refused "profile missing (dry run)"
check "profile missing (dry run): only list-profiles was called" '[[ "$(ncalls "^configure list-profiles")" -eq 1 && "$(calls | grep -c .)" -eq 1 ]]'

# --- distributions
fresh; export FAKE_DISTS=""; run; refused "zero matching distributions"
fresh; export FAKE_DISTS="EONE1	ETWO2"; run; refused "two matching distributions"
fresh; export FAKE_DISTS="E2VZAEHG902MOO"; run; refused "the inkhk3 distribution id"
fresh; export FAKE_ALIASES="djedworks.com	www.djedworks.com	inkhk3.org"; run
refused "distribution also carrying inkhk3.org"
fresh; export FAKE_ALIASES="djedworks.com"; run; refused "distribution without the www alias"
fresh; export FAKE_ORIGINS="static-site-inkhk3-org.s3.us-east-2.amazonaws.com"; run --live
refused "wrong origin"; check "wrong origin: no upload" '[[ "$(ncalls "^s3 cp")" -eq 0 ]]'
fresh; export FAKE_ORIGINS="evil.example.com"; run --live; refused "non-S3 origin"
fresh; export FAKE_ORIGINS="static-site-djedworks-com.s3.us-east-2.amazonaws.com	other.s3.us-east-2.amazonaws.com"; run; refused "two origins"

# --- bad content (dry run is enough: the checks run before any upload)
bad_content() {  # bad_content NAME 'shell snippet run inside $W/site'
  fresh; (cd "$W/site" && eval "$2"); run --live
  refused "bad content: $1"
  check "bad content ($1): no upload, invalidation or delete" '[[ "$(ncalls "^(s3 cp|s3api delete|cloudfront create)")" -eq 0 ]]'
}
bad_content "unexpected type"      'echo x > logo.png'
bad_content "dotfile"              'echo x > .secret'
bad_content "dot directory"        'mkdir .git; echo x > .git/HEAD'
bad_content "symlink"              'ln -s /etc/hosts link.css'
bad_content "template braces {{"   'echo "{{ x }}" >> index.html'
bad_content "template braces }}"   'echo "x }}" >> style.css'
bad_content "[PROVIDER]"           'echo "<p>[PROVIDER]</p>" >> index.html'
bad_content "[WORDING"             'echo "<p>[WORDING TBD]</p>" >> index.html'
bad_content "the word LLC"         'echo "<p>Acme LLC</p>" >> index.html'
bad_content "the word llc (lower)" 'echo "<p>an llc</p>" >> index.html'
bad_content "inkhk3"               'echo "<p>inkhk3</p>" >> index.html'
bad_content "inkhk3 in a name"     'echo x > inkhk3.css'
bad_content "missing index.html"   'rm index.html'
bad_content "no noindex meta"      'grep -v noindex index.html > i && mv i index.html'
bad_content "odd file name"        'echo x > "a b.css"'
fresh; echo "<p>a collab of ours</p>" >> "$W/site/index.html"; run
check "a word merely containing 'llc' is fine" '[[ $RC -eq 0 ]]'

# --- stale limit
fresh; export FAKE_BUCKET_KEYS="index.html $(for i in $(seq 1 21); do printf 's%s.css ' "$i"; done)"; run --live
refused "21 stale objects"; check "21 stale: nothing mutated" '[[ "$(ncalls "^(s3 cp|s3api delete|cloudfront create)")" -eq 0 ]]'
fresh; export FAKE_BUCKET_KEYS="index.html $(for i in $(seq 1 20); do printf 's%s.css ' "$i"; done)"; run --live
check "exactly 20 stale is allowed" '[[ $RC -eq 0 && "$(ncalls "^s3api delete-object")" -eq 20 ]]'

# --- failures stop the run
fresh; export FAKE_BUCKET_KEYS="index.html old.css" FAKE_FAIL_CP="style.css"; run --live
refused "failed asset upload"
check "failed upload: no index.html, invalidation or delete" '[[ "$(ncalls "^(s3api delete|cloudfront create|cloudfront wait)")" -eq 0 && "$(ncalls "^s3 cp .*index.html")" -eq 0 ]]'
fresh; export FAKE_BUCKET_KEYS="index.html old.css" FAKE_FAIL_CP="index.html"; run --live
refused "failed index.html upload"
check "failed index.html upload: no invalidation or delete" '[[ "$(ncalls "^(s3api delete|cloudfront create|cloudfront wait)")" -eq 0 ]]'

# --- nothing ever names the inkhk3 bucket or distribution
fresh; export FAKE_BUCKET_KEYS="index.html old.css"; run --live
check "a full live run never names the inkhk3 bucket or distribution" '! grep -q -E "inkhk3|E2VZAEHG902MOO" "$FAKE_AWS_LOG"'
check "temp dir cleaned up" '[[ -z "$(ls "$T/tmp")" ]]'

echo
echo "passed: $pass, failed: $fail"
[[ $fail -eq 0 ]] || exit 1

#!/usr/bin/env bash
# Tests djedworks/deploy.sh against a fake aws (tests/fake-aws.sh). The fake is first on PATH and the real aws is not on
# PATH at all; AWS_* is unset and HOME is a temp dir. No AWS, no network. Works with macOS bash 3.2.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DJ="$(dirname "$HERE")"
T="$(mktemp -d "${TMPDIR:-/tmp}/djedworks-test.XXXXXX")"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/bin" "$T/home" "$T/tmp"
cp "$HERE/fake-aws.sh" "$T/bin/aws"; cp "$HERE/fake-curl.sh" "$T/bin/curl"; chmod +x "$T/bin/aws" "$T/bin/curl"
unset $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p') 2>/dev/null || true
export TMPDIR="$T/tmp" HOME="$T/home" PATH="$T/bin:/usr/bin:/bin" FAKE_AWS_LOG="$T/log"
[[ "$(command -v aws)" == "$T/bin/aws" ]] || { echo "FAIL - fake aws is not first on PATH"; exit 1; }

[[ "$(command -v curl)" == "$T/bin/curl" ]] || { echo "FAIL - fake curl is not first on PATH"; exit 1; }

fail=0; pass=0
ok() { echo "ok   - $1"; pass=$((pass + 1)); }
bad() { echo "FAIL - $1"; fail=$((fail + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1"; fi; }

W=""
fresh() {  # fresh copy of deploy.sh + site in a temp tree; clears the log and the FAKE_* variables
  W="$T/w$RANDOM$RANDOM"; mkdir -p "$W"
  cp "${DEPLOY_SH:-$DJ/deploy.sh}" "$W/deploy.sh"; cp -R "$DJ/site" "$W/site"
  : > "$FAKE_AWS_LOG"; rm -f "$FAKE_AWS_LOG".*
  unset $(env | sed -n 's/^\(FAKE_[A-Za-z0-9_]*\)=.*/\1/p' | grep -v '^FAKE_AWS_LOG$') 2>/dev/null || true
  export FAKE_SITE_DIR="$W/site"
}
mh() {  # manifest hash of $W/site, computed independently of deploy.sh
  (cd "$W/site" && find . -type f | sed 's#^\./##' | LC_ALL=C sort | while IFS= read -r k; do
    printf '%s  %s\n' "$(shasum -a 256 "$k" | cut -d' ' -f1)" "$k"; done | shasum -a 256 | cut -d' ' -f1)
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

# --- manifest, approval hash
fresh; run
H1="$(sed -n 's/^manifest hash: //p' <<< "$OUT")"
check "dry run prints the manifest lines (sha256, two spaces, key)" 'grep -q -E "^[0-9a-f]{64}  index.html$" <<< "$OUT" && grep -q -E "^[0-9a-f]{64}  style.css$" <<< "$OUT"'
check "dry run: manifest hash equals the independently computed one" '[[ "$H1" == "$(mh)" && ${#H1} -eq 64 ]]'
check "dry run: last line is the exact --live command with the hash" '[[ "$(tail -n 1 <<< "$OUT")" == "djedworks/deploy.sh --live $H1" ]]'
check "dry run never curls" '[[ ! -e "$FAKE_AWS_LOG.curl" ]]'
fresh; echo " " >> "$W/site/style.css"; run
check "one changed byte changes the hash" '[[ "$(sed -n "s/^manifest hash: //p" <<< "$OUT")" != "$H1" ]]'
fresh; run; check "same files, same hash" '[[ "$(sed -n "s/^manifest hash: //p" <<< "$OUT")" == "$H1" ]]'
G="$(printf '%064d' 0)"
fresh; run --live;                 check "--live alone: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run "$G";                   check "hash alone: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run --live abc;             check "short hash: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run --live "${G}0";         check "65-char hash: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run --live "$(printf 'A%063d' 0)"; check "uppercase hash: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run --live "$G" extra;      check "hash plus extra: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run "$G" --live;            check "hash before --live: exit 2, no aws call" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run --dry-run "$G";         check "dry run takes no hash: exit 2" '[[ $RC -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
fresh; run --live "$G"
refused "a hash that does not match the upload set"
check "mismatch: no mutating call, no curl" '[[ "$(ncalls "^(s3 cp|s3api delete|cloudfront create)")" -eq 0 && ! -e "$FAKE_AWS_LOG.curl" ]]'
check "mismatch: prints both hashes" 'grep -q "$G" <<< "$OUT" && grep -q "$(mh)" <<< "$OUT"'
for change in add remove edit; do
  fresh; run; AH="$(sed -n 's/^manifest hash: //p' <<< "$OUT")"
  case "$change" in
    add) echo "p{margin:0}" > "$W/site/extra.css" ;;
    remove) rm "$W/site/style.css" ;;
    edit) echo "/* x */" >> "$W/site/style.css" ;;
  esac
  : > "$FAKE_AWS_LOG"; rm -f "$FAKE_AWS_LOG".*; run --live "$AH"
  refused "file $change after approval"
  check "file $change after approval: nothing mutated" '[[ "$(ncalls "^(s3 cp|s3api delete|cloudfront create)")" -eq 0 ]]'
done
fresh; export FAKE_TAMPER_BEFORE=1; run --live "$(mh)"
refused "dist changed before the first upload"
check "changed before upload: no upload, invalidation or delete" '[[ "$(ncalls "^(s3 cp|s3api delete|cloudfront create)")" -eq 0 ]]'
fresh; export FAKE_TAMPER_AFTER=1 FAKE_BUCKET_KEYS="index.html old.css"; run --live "$(mh)"
refused "dist changed during the upload"
check "changed after upload: no invalidation, no deletion" '[[ "$(ncalls "^(s3api delete|cloudfront create|cloudfront wait)")" -eq 0 ]]'

# --- live check against the site
fresh; export FAKE_BUCKET_KEYS="index.html old.css"; run --live "$(mh)"
check "live check: success, all three fetched" '[[ $RC -eq 0 && "$(wc -l < "$FAKE_AWS_LOG.curl" | tr -d " ")" -eq 3 ]]'
check "live check: one line with the count and the hash" 'grep -q "live check ok: 3 .*$(mh)" <<< "$OUT"'
check "live check: fetches / and each key from https://djedworks.com only" 'grep -c "https://djedworks.com/" "$FAKE_AWS_LOG.curl" | grep -q 3 && ! grep -v "https://djedworks.com/" "$FAKE_AWS_LOG.curl" | grep -q .'
check "live check: curl -q first, no redirects, identity encoding, timeouts, retries" '! grep -v -E "^curl -q .*Accept-Encoding: identity.*--max-time [0-9]+.*--connect-timeout [0-9]+.*--retry [0-9]+" "$FAKE_AWS_LOG.curl" | grep -q . && ! grep -q -E -- " -L|--location" "$FAKE_AWS_LOG.curl"'
SEQ2="$(sed -E 's#^aws s3 cp [^ ]*/([^ /]+) .*#cp \1#; s#^aws cloudfront create.*#invalidate#; s#^aws cloudfront wait.*#wait#; s#^curl .*#livecheck#; s#^aws s3api delete-object.*--key ([^ ]+).*#delete \1#' "$FAKE_AWS_LOG.seq" | grep -E '^(cp |invalidate|wait|livecheck|delete )' | uniq | tr '\n' ',')"
check "order: upload, invalidate, wait, live check, delete" '[[ "$SEQ2" == "cp style.css,cp index.html,invalidate,wait,livecheck,delete old.css," ]]'
for kind in hash 404 redirect error empty200; do
  for bp in style.css /; do
    fresh; export FAKE_BUCKET_KEYS="index.html old.css" FAKE_CURL_BAD_PATH="$bp" FAKE_CURL_KIND="$kind"; run --live "$(mh)"
    check "live check $kind on $bp: non-zero exit and LIVE CHECK FAILED" '[[ $RC -ne 0 ]] && grep -q "LIVE CHECK FAILED" <<< "$OUT"'
    check "live check $kind on $bp: nothing deleted, bad key printed" '[[ "$(ncalls "^s3api delete-object")" -eq 0 ]] && grep -q -E "^bad: (style.css|/) " <<< "$OUT"'
  done
done
fresh; export FAKE_CURL_BAD_PATH=style.css FAKE_CURL_KIND=hash; run --live "$(mh)"
check "hash mismatch prints expected and got hashes" 'grep -E "^bad: style.css " <<< "$OUT" | grep -q -E "expected [0-9a-f]{64} got [0-9a-f]{64}"'
fresh; hostile_proxy() { export HTTP_PROXY=http://evil HTTPS_PROXY=http://evil ALL_PROXY=http://evil http_proxy=http://evil https_proxy=http://evil all_proxy=http://evil CURL_HOME=/evil CURL_CA_BUNDLE=/evil SSL_CERT_FILE=/evil SSL_CERT_DIR=/evil; }
hostile_proxy; run --live "$(mh)"; unset HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy CURL_HOME CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR
check "hostile proxy/curl variables: curl sees none of them" '[[ $RC -eq 0 && -f "$FAKE_AWS_LOG.curl" && ! -s "$FAKE_AWS_LOG.curlenv" ]]'

# --- dry run
fresh; export FAKE_BUCKET_KEYS="index.html old.css"; run
check "dry run succeeds" '[[ $RC -eq 0 ]]'
check "dry run makes no mutating call" '[[ "$(ncalls "^(s3 (cp|sync|rm|mv)|s3api (put|delete)|cloudfront (create|update|delete|wait))")" -eq 0 ]]'
check "dry run lists the stale key and would-uploads" 'grep -q "s3://static-site-djedworks-com/old.css" <<< "$OUT" && grep -q "would upload: index.html" <<< "$OUT"'
check "dry run does the identity and distribution reads" '[[ "$(ncalls "sts get-caller-identity")" -eq 1 && "$(ncalls "cloudfront list-distributions")" -ge 3 ]]'
check "every call ran under the djedworks profile" '! grep -v "^AWS_PROFILE=web-djedworks-deploy ::" "$FAKE_AWS_LOG" | grep -q .'

# --- live order
fresh; export FAKE_BUCKET_KEYS="index.html style.css old.css"; run --live "$(mh)"
check "live succeeds" '[[ $RC -eq 0 ]]'
check "live: the only calls are the expected ones" '! calls | grep -v -E "^(configure list-profiles|sts get-caller-identity|cloudfront list-distributions|cloudfront create-invalidation|cloudfront wait|s3 cp|s3api list-objects-v2|s3api delete-object)" | grep -q .'
SEQ="$(calls | grep -E '^(s3 cp|cloudfront create|cloudfront wait|s3api delete)' | sed -E 's#^s3 cp [^ ]*/([^ /]+) .*#cp \1#; s#^cloudfront create.*#invalidate#; s#^cloudfront wait.*#wait#; s#^s3api delete-object.*--key ([^ ]+).*#delete \1#' | tr '\n' ',')"
check "live order is cp style.css, cp index.html, invalidate, wait, delete old.css" '[[ "$SEQ" == "cp style.css,cp index.html,invalidate,wait,delete old.css," ]]'
check "uploads carry content type and cache-control" '[[ "$(ncalls "^s3 cp .*--content-type text/(html|css); charset=utf-8 --cache-control public, max-age=300")" -eq 2 ]]'
check "live prints check commands but fetches nothing" 'grep -q "curl -sI https://djedworks.com/" <<< "$OUT"'

# --- identity
fresh; export FAKE_ARN="arn:aws:sts::076479453187:assumed-role/web-site-deploy/x"; run --live "$(mh)"
refused "wrong role"; check "wrong role: nothing after the identity check" '[[ "$(ncalls "^(s3|cloudfront)")" -eq 0 ]]'
fresh; export FAKE_ACCOUNT=111111111111; run --live "$(mh)"
refused "wrong account (Account field)"; check "wrong account: no s3/cloudfront call" '[[ "$(ncalls "^(s3|cloudfront)")" -eq 0 ]]'
fresh; export FAKE_ARN="arn:aws:sts::111111111111:assumed-role/web-djedworks-deploy/x"; run --live "$(mh)"
refused "wrong account (ARN)"
fresh; export FAKE_ARN="arn:aws:iam::076479453187:user/someone"; run --live "$(mh)"
refused "an IAM user instead of the role"
fresh; export FAKE_ARN="arn:aws:sts::076479453187:assumed-role/web-djedworks-deploy-x/y"; run --live "$(mh)"
refused "a role whose name only starts with the right one"

# --- environment is ignored
fresh; export BUCKET=static-site-inkhk3-org ALIAS=inkhk3.org DEPLOY_PROFILE=web-site-deploy AWS_PROFILE=web-site-deploy ROLE_NAME=web-site-deploy PROFILE=default
run --live "$(mh)"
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
fresh; rm -f "$FAKE_AWS_LOG.env"; hostile; run --live "$(mh)"; unset $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p')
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
  run --live "$(mh)"; unset $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p')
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
fresh; export FAKE_ORIGINS="static-site-inkhk3-org.s3.us-east-2.amazonaws.com"; run --live "$(mh)"
refused "wrong origin"; check "wrong origin: no upload" '[[ "$(ncalls "^s3 cp")" -eq 0 ]]'
fresh; export FAKE_ORIGINS="evil.example.com"; run --live "$(mh)"; refused "non-S3 origin"
fresh; export FAKE_ORIGINS="static-site-djedworks-com.s3.us-east-2.amazonaws.com	other.s3.us-east-2.amazonaws.com"; run; refused "two origins"

# --- bad content (dry run is enough: the checks run before any upload)
bad_content() {  # bad_content NAME 'shell snippet run inside $W/site'
  fresh; (cd "$W/site" && eval "$2"); run --live "$(mh)"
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
fresh; export FAKE_BUCKET_KEYS="index.html $(for i in $(seq 1 21); do printf 's%s.css ' "$i"; done)"; run --live "$(mh)"
refused "21 stale objects"; check "21 stale: nothing mutated" '[[ "$(ncalls "^(s3 cp|s3api delete|cloudfront create)")" -eq 0 ]]'
fresh; export FAKE_BUCKET_KEYS="index.html $(for i in $(seq 1 20); do printf 's%s.css ' "$i"; done)"; run --live "$(mh)"
check "exactly 20 stale is allowed" '[[ $RC -eq 0 && "$(ncalls "^s3api delete-object")" -eq 20 ]]'

# --- failures stop the run
fresh; export FAKE_BUCKET_KEYS="index.html old.css" FAKE_FAIL_CP="style.css"; run --live "$(mh)"
refused "failed asset upload"
check "failed upload: no index.html, invalidation or delete" '[[ "$(ncalls "^(s3api delete|cloudfront create|cloudfront wait)")" -eq 0 && "$(ncalls "^s3 cp .*index.html")" -eq 0 ]]'
fresh; export FAKE_BUCKET_KEYS="index.html old.css" FAKE_FAIL_CP="index.html"; run --live "$(mh)"
refused "failed index.html upload"
check "failed index.html upload: no invalidation or delete" '[[ "$(ncalls "^(s3api delete|cloudfront create|cloudfront wait)")" -eq 0 ]]'

# --- nothing ever names the inkhk3 bucket or distribution
fresh; export FAKE_BUCKET_KEYS="index.html old.css"; run --live "$(mh)"
check "a full live run never names the inkhk3 bucket or distribution" '! grep -q -E "inkhk3|E2VZAEHG902MOO" "$FAKE_AWS_LOG"'
check "temp dir cleaned up" '[[ -z "$(ls "$T/tmp")" ]]'

# --- mutation check: with each safety line removed from a copy of deploy.sh, this suite must fail
if [[ -z "${DEPLOY_SH:-}" ]]; then
  mutate() {  # mutate NAME SED-EXPRESSION
    local m="$T/mut-$1.sh" rc=0
    sed -E "$2" "$DJ/deploy.sh" > "$m"; chmod +x "$m"
    if cmp -s "$m" "$DJ/deploy.sh"; then bad "mutation '$1' did not change deploy.sh (test is stale)"; return; fi
    DEPLOY_SH="$m" "$HERE/deploy.test.sh" > "$T/mut-$1.out" 2>&1 || rc=$?
    check "mutation killed: $1 (suite fails without it)" '[[ $rc -ne 0 ]]'
  }
  mutate "approved-hash comparison" 's/^if \[\[ \$LIVE -eq 1 && "\$MANIFEST_HASH" != "\$APPROVED" \]\]; then$/if false; then/'
  mutate "verify_manifest before the first upload" '/^verify_manifest "before the first upload"$/d'
  mutate "verify_manifest after the last upload" '/^verify_manifest "during the upload/d'
  mutate "live_check call" '/^live_check$/d'
  mutate "rm -f of the body file" '/^ +rm -f "\$body"/d'
fi

echo
echo "passed: $pass, failed: $fail"
[[ $fail -eq 0 ]] || exit 1

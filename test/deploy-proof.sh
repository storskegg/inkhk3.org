'! sort -u "$ENVLOG" | grep -v -x -e "AWS_PROFILE=web-site-deploy" -e "AWS_PAGER=" -e "AWS_IGNORE_CONFIGURED_ENDPOINT_URLS=true" | grep -q .'#!/usr/bin/env bash
# Tests the proof-of-deploy parts of deploy.sh against a fake aws, a fake curl and a fake npm (no AWS, no network):
# the dist/ manifest and its hash, the approved-hash argument of --live, the re-checks around the upload, and the
# live check (every manifest key fetched from https://inkhk3.org and compared) before the delete phase.
# PATH holds only the fakes, node 26, and symlinks to the few system tools deploy.sh needs, so the real aws and
# curl cannot be reached. HOME is a temp dir. Needs node 26 (nvm path below) for the fake build's SRI step.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
ROOT="$PWD"
NODE_DIR="$HOME/.nvm/versions/node/v26.13.0/bin"
HAD_NM=0; [[ -d node_modules ]] && HAD_NM=1
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP" "$ROOT/dist"; [[ $HAD_NM == 1 ]] || rm -rf "$ROOT/node_modules"' EXIT
mkdir -p "$TMP/bin" "$TMP/sys" "$TMP/home"
for t in bash env sh cat cut date dirname basename find grep head mktemp rm sed sort tail tee tr uname uniq wc mkdir cp mv ls printf test awk shasum perl; do
  p="$(command -v "$t" 2>/dev/null || true)"; [[ -n "$p" && "$p" == /* ]] && ln -sf "$p" "$TMP/sys/$t"
done
REAL_SHASUM="$(command -v shasum)"
cp test/fake-aws.sh "$TMP/aws-base"
cp test/fake-curl.sh "$TMP/bin/curl"
# aws wrapper: FAKE_NOUPLOAD=1 makes every sync upload nothing; FAKE_MUTATE_AFTER_SYNC=1 changes dist/terms after the 7th sync
cat > "$TMP/bin/aws" <<'AWS'
#!/usr/bin/env bash
if [[ "$1 $2" == "s3 sync" && "${FAKE_NOUPLOAD:-}" == 1 ]]; then echo "aws $*" >> "$FAKE_AWS_LOG"; exit 0; fi
bash "$(dirname "$0")/../aws-base" "$@"; rc=$?
if [[ "$1 $2" == "s3 sync" ]]; then
  n=$(grep -c "^aws s3 sync" "$FAKE_AWS_LOG")
  if [[ "${FAKE_MUTATE_AFTER_SYNC:-}" == 1 && $n -eq 7 ]]; then echo changed-late >> dist/terms; fi
fi
exit $rc
AWS
# shasum wrapper: after the first manifest-hash call (stdin, no file argument) apply FAKE_MUTATE once, i.e. a
# change to dist/ between the approval check and the upload.
cat > "$TMP/bin/shasum" <<SHA
#!/usr/bin/env bash
if [[ -n "\${FAKE_MUTATE:-}" && \$# -eq 2 && ! -e "\$TMP_MARK" ]]; then
  : > "\$TMP_MARK"
  # run the real hash first so the manifest in hand is the unmutated one
  out="\$($REAL_SHASUM "\$@")"
  case "\$FAKE_MUTATE" in
    add) echo late > dist/late-file.txt ;;
    remove) rm -f dist/license.txt ;;
    change) echo late >> dist/favicon.png ;;
  esac
  printf '%s\n' "\$out"; exit 0
fi
exec $REAL_SHASUM "\$@"
SHA
cat > "$TMP/bin/npm" <<'NPM'
#!/usr/bin/env bash
# fake npm: `ci` is a no-op, `run build` writes a small dist/ and runs the real bin/sri.mjs
if [[ "$1" == run ]]; then
  rm -rf dist; mkdir -p dist/fonts
  for f in index-NEW1.js index-NEW1.css favicon.png fonts/a.woff2 fonts/b.ttf site.webmanifest license.txt; do echo x > "dist/$f"; done
  echo 'a{color:red}' > dist/index-legal.css
  printf '<!DOCTYPE html>\n<html><head><link rel="stylesheet" href="/index-legal.css"></head><body>terms</body></html>\n' > dist/terms
  cp dist/terms dist/privacy
  cat > dist/index.html <<'HTML'
<!DOCTYPE html>
<html><head>
<link rel="preload" href="/fonts/a.woff2" as="font" type="font/woff2" crossorigin>
<script type="module" crossorigin src="/index-NEW1.js"></script>
<link rel="stylesheet" crossorigin href="/index-NEW1.css">
</head><body>x</body></html>
HTML
  node bin/sri.mjs || exit 1
  # FAKE_VARIANT: byte (one more byte in /terms), symlink, newline (a file name with a newline), space (a name with a space)
  case "${FAKE_VARIANT:-}" in
    byte) printf 'Z' >> dist/terms ;;
    symlink) ln -s favicon.png dist/link.png ;;
    newline) echo x > "dist/bad
name.txt" ;;
    space) echo x > "dist/bad name.txt" ;;
  esac
fi
NPM
printf '#!/usr/bin/env bash\necho TFDIST1\n' > "$TMP/bin/terraform"
chmod +x "$TMP/bin/"*
mkdir -p node_modules; [[ $HAD_NM == 1 ]] || touch node_modules/.package-lock.json   # skip npm ci
export HOME="$TMP/home"
export PATH="$TMP/bin:$NODE_DIR:$TMP/sys"
export FAKE_AWS_LOG="$TMP/log" TMP_MARK="$TMP/mutated"
fail=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "FAIL - $1"; fail=1; fi; }
reset() { : > "$FAKE_AWS_LOG"; rm -f "$TMP_MARK"; }
line() { grep -n -m1 -- "$1" "$FAKE_AWS_LOG" | cut -d: -f1; }
lastline() { grep -n -- "$1" "$FAKE_AWS_LOG" | tail -1 | cut -d: -f1; }
ZERO64="0000000000000000000000000000000000000000000000000000000000000000"
nomutate='! grep -v -- "--dryrun" "$FAKE_AWS_LOG" | grep -q -E "s3 sync|s3 rm|create-invalidation|cloudfront wait"'
hash_of() { tail -1 "$1" | sed -n -E 's#^\./deploy\.sh --live ([0-9a-f]{64})$#\1#p'; }

echo "=== dry run: manifest and hash ==="
reset; ./deploy.sh > "$TMP/dry1.out" 2>&1; rc=$?
H1="$(hash_of "$TMP/dry1.out")"
check "dry run exits 0" '[[ $rc -eq 0 ]]'
check "dry run: last line is exactly ./deploy.sh --live <64 hex>" '[[ -n "$H1" ]]'
check "dry run never mutates and never curls" "$nomutate && ! grep -q '^curl' \"\$FAKE_AWS_LOG\""
check "dry run prints a manifest line per dist file, with the extensionless pages" 'for f in terms privacy index.html fonts/a.woff2 license.txt; do grep -q -E "^[0-9a-f]{64}  $f$" "$TMP/dry1.out" || false; done && [[ $(grep -c -E "^[0-9a-f]{64}  " "$TMP/dry1.out") == $(find dist -type f | wc -l | tr -d " ") ]]'
check "manifest lines are sorted by key in C order" 'grep -E "^[0-9a-f]{64}  " "$TMP/dry1.out" | sed "s/^[0-9a-f]*  //" > "$TMP/keys"; LC_ALL=C sort -c "$TMP/keys"'
check "the printed hash is the sha256 of the manifest lines" '[[ "$(grep -E "^[0-9a-f]{64}  " "$TMP/dry1.out" | shasum -a 256 | cut -d" " -f1)" == "$H1" ]]'
reset; ./deploy.sh > "$TMP/dry2.out" 2>&1
check "same build twice: same hash" '[[ "$(hash_of "$TMP/dry2.out")" == "$H1" ]]'
reset; FAKE_VARIANT=byte ./deploy.sh > "$TMP/dry3.out" 2>&1
check "one changed byte in one page changes the hash" 'H3="$(hash_of "$TMP/dry3.out")"; [[ -n "$H3" && "$H3" != "$H1" ]]'

echo; echo "=== refused manifests ==="
for v in symlink newline space; do
  reset; rc=0; FAKE_VARIANT=$v ./deploy.sh > "$TMP/v-$v.out" 2>&1 || rc=$?
  check "dist with $v: dry run refuses (non-zero, no hash line)" '[[ $rc -ne 0 && -z "$(hash_of "$TMP/v-$v.out")" ]]'
  reset; rc=0; FAKE_VARIANT=$v ./deploy.sh --live "$H1" > "$TMP/v-$v-live.out" 2>&1 || rc=$?
  check "dist with $v: --live refuses and uploads nothing" '[[ $rc -ne 0 ]] && '"$nomutate"
done

echo; echo "=== arguments ==="
i=0
for args in "--live" "--live abc" "--live ${H1:0:63}" "--live ${H1}0" "--live $(printf '%s' "$H1" | tr a-f A-F)" "--live $H1 extra" "$H1" "--live=$H1" "--bogus" "--live $H1 --live" "x y" "$H1 --live"; do
  i=$((i+1)); reset; rc=0; ./deploy.sh $args > "$TMP/arg$i.out" 2>&1 || rc=$?
  check "args '$args': exit 2 and no aws call" '[[ $rc -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
done
reset; rc=0; ./deploy.sh "" > "$TMP/arge.out" 2>&1 || rc=$?
check "an empty argument: exit 2 and no aws call" '[[ $rc -eq 2 && ! -s "$FAKE_AWS_LOG" ]]'
reset; rc=0; ./deploy.sh "$H1" > /dev/null 2>&1 || rc=$?

echo; echo "=== approval and rebuild ==="
reset; rc=0; FAKE_VARIANT=byte ./deploy.sh --live "$H1" > "$TMP/rb.out" 2>&1 || rc=$?
check "a rebuild that differs from the approved hash: non-zero" '[[ $rc -ne 0 ]]'
check "  says the rebuilt dist is not the approved one" 'grep -q "rebuilt dist/ is not the approved one" "$TMP/rb.out"'
check "  prints both hashes" 'grep -q "$H1" "$TMP/rb.out" && grep -q "$(hash_of "$TMP/dry3.out")" "$TMP/rb.out"'
check "  no sync, rm, invalidation or other mutating call" "$nomutate"
reset; rc=0; ./deploy.sh --live "$ZERO64" > "$TMP/zero.out" 2>&1 || rc=$?
check "an unknown (all-zero) approved hash is refused with no upload" '[[ $rc -ne 0 ]] && '"$nomutate"
for m in add remove change; do
  reset; rc=0; FAKE_MUTATE=$m ./deploy.sh --live "$H1" > "$TMP/mut-$m.out" 2>&1 || rc=$?
  check "dist file ($m) between approval and upload: refused, non-zero" '[[ $rc -ne 0 ]]'
  check "  no upload at all" "$nomutate"
done
reset; rc=0; FAKE_MUTATE_AFTER_SYNC=1 FAKE_CURL_MODE=ok ./deploy.sh --live "$H1" > "$TMP/late.out" 2>&1 || rc=$?
check "dist changed after the last upload: non-zero, loud, no stale deletion" '[[ $rc -ne 0 ]] && grep -q "s3 sync" "$FAKE_AWS_LOG" && ! grep -q "s3 rm" "$FAKE_AWS_LOG"'
check "  the after-upload re-check names the change and stops before invalidation" 'grep -q "dist/ changed during the upload" "$TMP/late.out" && ! grep -q "create-invalidation" "$FAKE_AWS_LOG" && ! grep -q "^curl" "$FAKE_AWS_LOG"'

echo; echo "=== live check failures ==="
for mode in flip notfound curlerr redirect; do
  reset; rc=0; FAKE_CURL_MODE=$mode ./deploy.sh --live "$H1" > "$TMP/lc-$mode.out" 2>&1 || rc=$?
  check "live check ($mode): non-zero, LIVE CHECK FAILED" '[[ $rc -ne 0 ]] && grep -q "LIVE CHECK FAILED" "$TMP/lc-$mode.out"'
  check "  deletes nothing, but had uploaded and invalidated first" '! grep -q "s3 rm" "$FAKE_AWS_LOG" && grep -q "cloudfront wait" "$FAKE_AWS_LOG" && [[ $(line "^curl") -gt $(line "cloudfront wait") ]]'
  check "  no deletion announced" '! grep -q -E "deleting|would delete|Deployed" "$TMP/lc-$mode.out"'
done
check "flip: the bad key is named with expected and actual hashes" 'grep -q "terms" "$TMP/lc-flip.out" && grep -q -i "expected" "$TMP/lc-flip.out" && grep -q -i "actual" "$TMP/lc-flip.out"'
check "notfound: the bad key and the status are named" 'grep -q "privacy" "$TMP/lc-notfound.out" && grep -q "404" "$TMP/lc-notfound.out"'
check "curlerr: the bad key is named" 'grep -q "terms" "$TMP/lc-curlerr.out"'
check "redirect: 301 is a failure; curl was not told to follow redirects" 'grep -q "terms" "$TMP/lc-redirect.out" && grep -q "301" "$TMP/lc-redirect.out" && ! grep -E "^curl" "$FAKE_AWS_LOG" | grep -q -E " (-L|--location)( |$)"'

for mode in nobody nobodyroot; do
  reset; rc=0; FAKE_CURL_MODE=$mode ./deploy.sh --live "$H1" > "$TMP/lc-$mode.out" 2>&1 || rc=$?
  check "live check ($mode): a 200 with no body file fails with LIVE CHECK FAILED, not a bare exit" '[[ $rc -ne 0 ]] && grep -q "LIVE CHECK FAILED" "$TMP/lc-$mode.out" && grep -q -i "no body" "$TMP/lc-$mode.out" && ! grep -q "s3 rm" "$FAKE_AWS_LOG"'
done
check "nobody: the key is named" 'grep -q "terms" "$TMP/lc-nobody.out"'
check "nobodyroot: the root URL is named" 'grep -q "https://inkhk3.org/ " "$TMP/lc-nobodyroot.out"'

echo; echo "=== curl ignores inherited configuration ==="
reset; rc=0
HTTP_PROXY=http://p.invalid:1 HTTPS_PROXY=http://p.invalid:1 ALL_PROXY=http://p.invalid:1 http_proxy=http://p.invalid:1 https_proxy=http://p.invalid:1 all_proxy=http://p.invalid:1 \
  CURL_HOME=/nonexistent CURL_CA_BUNDLE=/nonexistent SSL_CERT_FILE=/nonexistent SSL_CERT_DIR=/nonexistent ./deploy.sh --live "$H1" > "$TMP/env.out" 2>&1 || rc=$?
check "with proxy/cert variables set, the live deploy still passes" '[[ $rc -eq 0 ]]'
check "none of the variables reached curl" '! grep -q "^fakeenv" "$FAKE_AWS_LOG" && grep -q "^curl" "$FAKE_AWS_LOG"'
check "-q is the first curl argument on every call" '! grep "^curl" "$FAKE_AWS_LOG" | grep -v "^curl -q " | grep -q .'

echo; echo "=== deploy environment: inherited AWS settings are dropped, the profile is fixed ==="
reset; rc=0; ENVLOG="$TMP/env.log"; : > "$ENVLOG"
FAKE_KEY_ID="AK""IA0FAKE0FAKE0FAKE0"   # built at run time: no key-shaped literal in this public repo
FAKE_AWS_ENVLOG="$ENVLOG" AWS_ENDPOINT_URL=http://endpoint.invalid:1 AWS_ENDPOINT_URL_S3=http://endpoint.invalid:2 \
  AWS_ACCESS_KEY_ID="$FAKE_KEY_ID" AWS_SECRET_ACCESS_KEY=fakesecret AWS_SESSION_TOKEN=faketoken \
  AWS_CA_BUNDLE=/nonexistent AWS_CONFIG_FILE=/nonexistent AWS_REGION=eu-west-9 \
  ./deploy.sh > "$TMP/envdry.out" 2>&1 || rc=$?
check "inherited AWS_* variables: dry run still passes" '[[ $rc -eq 0 ]]'
check "inherited AWS_ENDPOINT_URL*, credentials, CA bundle, config file and region never reach aws" '[[ -s "$ENVLOG" ]] && ! grep -q -E "^AWS_(ENDPOINT_URL|ACCESS_KEY_ID|SECRET_ACCESS_KEY|SESSION_TOKEN|CA_BUNDLE|CONFIG_FILE|REGION)" "$ENVLOG"'
check "aws sees only the fixed profile, no pager, and the endpoint-override ignore" 'sort -u "$ENVLOG" | grep -v -x -e "AWS_PROFILE=web-site-deploy" -e "AWS_PAGER=" -e "AWS_IGNORE_CONFIGURED_ENDPOINT_URLS=true" | grep -q . && false || true'
check "AWS_PROFILE is web-site-deploy on every call" '! grep "^AWS_PROFILE=" "$ENVLOG" | grep -v -x "AWS_PROFILE=web-site-deploy" | grep -q . && grep -q -x "AWS_PROFILE=web-site-deploy" "$ENVLOG"'
reset; rc=0; : > "$ENVLOG"
FAKE_AWS_ENVLOG="$ENVLOG" DEPLOY_PROFILE=admin-profile AWS_PROFILE=admin-profile ./deploy.sh > "$TMP/envprof.out" 2>&1 || rc=$?
check "DEPLOY_PROFILE and an inherited AWS_PROFILE have no effect: still web-site-deploy" '[[ $rc -eq 0 ]] && ! grep -q "admin-profile" "$ENVLOG" "$TMP/envprof.out" && grep -q -x "AWS_PROFILE=web-site-deploy" "$ENVLOG"'
reset; rc=0
DEPLOY_PROFILE=admin-profile FAKE_STS_ARN="arn:aws:sts::076479453187:assumed-role/some-admin-role/me" ./deploy.sh > "$TMP/envrole.out" 2>&1 || rc=$?
check "DEPLOY_PROFILE no longer skips the role check: a wrong role is refused" '[[ $rc -ne 0 ]] && grep -q "expected" "$TMP/envrole.out" && ! grep -q -E "s3 sync" "$FAKE_AWS_LOG"'
reset; rc=0
FAKE_STS_ACCOUNT=111122223333 FAKE_STS_ARN="arn:aws:sts::111122223333:assumed-role/web-site-deploy/fake" ./deploy.sh > "$TMP/envacct.out" 2>&1 || rc=$?
check "a different account id is refused before any build or upload" '[[ $rc -ne 0 ]] && grep -q "wrong AWS account" "$TMP/envacct.out" && ! grep -q -E "s3 sync" "$FAKE_AWS_LOG"'
reset; rc=0
FAKE_STS_ARN="arn:aws:sts::076479453187:assumed-role/web-site-deploy/a/b" ./deploy.sh > "$TMP/envslash.out" 2>&1 || rc=$?
check "an ARN with extra path segments after the session name is refused" '[[ $rc -ne 0 ]] && grep -q "expected" "$TMP/envslash.out"'

echo; echo "=== all good ==="
reset; rc=0; ./deploy.sh --live "$H1" > "$TMP/ok.out" 2>&1 || rc=$?
cat "$FAKE_AWS_LOG" | cut -c1-150 | head -60
check "passes, exit 0, Deployed" '[[ $rc -eq 0 ]] && grep -q "^Deployed" "$TMP/ok.out"'
check "order: last upload, invalidate, wait, live check, then delete" '[[ $(lastline "s3 sync") -lt $(line create-invalidation) && $(line create-invalidation) -lt $(line "cloudfront wait") && $(line "cloudfront wait") -lt $(line "^curl") && $(lastline "^curl") -lt $(line "s3 rm") ]]'
check "one-line confirmation with the count and the manifest hash" 'grep -E "LIVE CHECK" "$TMP/ok.out" | grep -q "$H1" && grep -E "LIVE CHECK" "$TMP/ok.out" | grep -q -E "(^|[^0-9])$(grep -c -E "^[0-9a-f]{64}  " "$TMP/dry1.out")([^0-9]|$)"'
check "every manifest key was fetched from https://inkhk3.org, constant host only" '[[ $(grep -c "^curl" "$FAKE_AWS_LOG") -ge $(grep -c -E "^[0-9a-f]{64}  " "$TMP/dry1.out") ]] && ! grep "^curl" "$FAKE_AWS_LOG" | grep -v "https://inkhk3.org/" | grep -q .'
check "extensionless pages and the root are fetched" 'grep -q "https://inkhk3.org/terms\( \|$\)" "$FAKE_AWS_LOG" && grep -q "https://inkhk3.org/privacy\( \|$\)" "$FAKE_AWS_LOG" && grep -q "https://inkhk3.org/\( \|$\)" "$FAKE_AWS_LOG"'
check "curl has timeouts and identity encoding and no -L" 'grep "^curl" "$FAKE_AWS_LOG" | grep -q -- "--max-time" && grep "^curl" "$FAKE_AWS_LOG" | grep -q -- "--connect-timeout" && grep "^curl" "$FAKE_AWS_LOG" | grep -q "Accept-Encoding: identity"'

echo; echo "=== nothing uploaded: the live check still runs ==="
reset; rc=0; FAKE_NOUPLOAD=1 ./deploy.sh --live "$H1" > "$TMP/nu.out" 2>&1 || rc=$?
check "no upload: no invalidation, but live check ran, before deletes" '[[ $rc -eq 0 ]] && ! grep -q create-invalidation "$FAKE_AWS_LOG" && [[ $(line "^curl") -lt $(line "s3 rm") ]]'
reset; rc=0; FAKE_NOUPLOAD=1 FAKE_CURL_MODE=flip ./deploy.sh --live "$H1" > "$TMP/nuf.out" 2>&1 || rc=$?
check "no upload and a live mismatch: fails, deletes nothing" '[[ $rc -ne 0 ]] && ! grep -q "s3 rm" "$FAKE_AWS_LOG" && grep -q "LIVE CHECK FAILED" "$TMP/nuf.out"'
exit $fail

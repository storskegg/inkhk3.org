#!/usr/bin/env bash
# Build the site and publish dist/ to S3, then invalidate CloudFront.
#   ./deploy.sh                    build + dry run only (nothing is changed in AWS); prints the manifest of dist/
#                                  and, last, the exact command to run for the live deploy
#   ./deploy.sh --live <hash>      build, check that dist/ still has the approved manifest hash, upload, invalidate
#                                  CloudFront, verify https://inkhk3.org serves every file byte for byte, then clean up
# The hash is sha256 of the manifest (sorted "<sha256>  <key>" lines of every file in dist/). A rebuild that differs
# from the approved hash stops before any upload; so does a change to dist/ before the first upload, and a change
# after the last one stops before the delete phase.
# Order matters: upload everything (no deletes, index.html last), invalidate and
# wait, check the live site against the manifest, and only then delete stale objects, so a page that is still
# cached never points at assets that are gone.
# AWS access: runs as the least-privilege IAM role web-site-deploy (profile "web-site-deploy" in ~/.aws/config), and
# only as that role in the expected account. Every inherited AWS_* variable is dropped; nothing in the environment
# changes the profile, endpoint or credentials.
set -euo pipefail

BUCKET="static-site-inkhk3-org"
ALIAS="inkhk3.org"
ROLE_NAME="web-site-deploy"
PROFILE="web-site-deploy"
ACCOUNT_ID="076479453187"
SHORT_CACHE="public, max-age=300"
IMMUTABLE_CACHE="public, max-age=31536000, immutable"
MAX_INVALIDATION_PATHS=20
# Hashed index-*.js/css objects uploaded within this many seconds are kept, so
# the previous deploy's pair survives for pages that still reference it.
KEEP_HASHED_SECONDS=86400

# The public host the live check fetches from. A constant on purpose: never taken from arguments or the environment.
LIVE_HOST="inkhk3.org"

LIVE=0
APPROVED=""
if [[ $# -eq 0 ]]; then
  :
elif [[ $# -eq 2 && "$1" == "--live" && "$2" =~ ^[0-9a-f]{64}$ ]]; then
  LIVE=1
  APPROVED="$2"
else
  echo "usage: $0 [--live <64-hex manifest hash printed by the dry run>]" >&2
  exit 2
fi

cd "$(dirname "${BASH_SOURCE[0]}")"

die() { echo "error: $*" >&2; exit 1; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
LOG="$WORK/upload.log"
MANIFEST="$WORK/manifest"

# --- node 26.x -------------------------------------------------------------
# On macOS the node must also be a native arm64 build (not x64 under Rosetta).
node_ok() {
  command -v node >/dev/null 2>&1 && [[ "$(node -v)" == v26.* ]] || return 1
  [[ "$(uname -s)" != Darwin || "$(node -p process.arch)" == arm64 ]]
}

if ! node_ok; then
  echo "node 26.x not active (found: $(node -v 2>/dev/null || echo none)); trying nvm..."
  if [[ -s "$HOME/.nvm/nvm.sh" ]]; then
    set +u
    # shellcheck source=/dev/null
    source "$HOME/.nvm/nvm.sh"
    nvm use || true
    set -u
  fi
  node_ok || die "an arm64 node 26.x is required (see .nvmrc); found $(node -v 2>/dev/null || echo none), arch $(node -p process.arch 2>/dev/null || echo unknown). On macOS node must be a native arm64 build: open an arm64 shell ('uname -m' prints arm64) and run 'nvm install 26'; nvm installs an arm64 Node there."
fi
echo "using node $(node -v)"

# --- aws: one profile, no inherited credentials -----------------------------------------------------------------
command -v aws >/dev/null 2>&1 || die "aws CLI not found; install it first."
# Drop every inherited AWS_* variable (credentials, endpoints, config and CA files, region, FIPS, role and token
# settings): the profile supplies everything. Then set only the three below.
for v in $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done
export AWS_PROFILE="$PROFILE"
export AWS_PAGER=""
export AWS_IGNORE_CONFIGURED_ENDPOINT_URLS=true
profiles="$(aws configure list-profiles)" || profiles=""
if ! grep -qx -- "$PROFILE" <<< "$profiles"; then
  die "AWS profile '$PROFILE' is not configured. Add this to ~/.aws/config and retry:

[profile web-site-deploy]
role_arn = arn:aws:iam::${ACCOUNT_ID}:role/${ROLE_NAME}
source_profile = default
region = us-east-2
duration_seconds = 3600
source_identity = web-site-deploy"
fi
# DJE-377: the role requires MFA, so this first call may ask for the MFA code (once per hour; the CLI caches the
# session). stderr is left open on purpose so the prompt shows; stdout is captured for the identity.
IDENT="$(aws sts get-caller-identity --query '[Account,Arn]' --output text)" \
  || die "could not get AWS credentials for profile '$PROFILE'. If the source profile's session has expired, run 'aws login' and retry."
IDENT_ACCOUNT="${IDENT%%$'\t'*}"
CALLER_ARN="${IDENT#*$'\t'}"
[[ "$IDENT_ACCOUNT" == "$ACCOUNT_ID" ]] || die "wrong AWS account: $IDENT_ACCOUNT (expected $ACCOUNT_ID)."
ARN_PREFIX="arn:aws:sts::${ACCOUNT_ID}:assumed-role/${ROLE_NAME}/"
if [[ "$CALLER_ARN" != "$ARN_PREFIX"?* || "${CALLER_ARN#"$ARN_PREFIX"}" == */* ]]; then
  die "expected ${ARN_PREFIX}<session>, but the caller is $CALLER_ARN. Check profile '$PROFILE' in ~/.aws/config."
fi
echo "using AWS identity $CALLER_ARN"

# --- build -----------------------------------------------------------------
if [[ ! -d node_modules || ! -f node_modules/.package-lock.json \
      || package-lock.json -nt node_modules/.package-lock.json ]]; then
  npm ci
fi
# Team rule "Clean before every build": remove dist/ here too (the npm build does it as well), and check.
node bin/clean.mjs
[[ ! -e dist ]] || die "dist/ still exists after clean; clean before every build"
npm run build
[[ -f dist/index.html ]] || die "dist/index.html missing after build"

# Subresource Integrity: every script/stylesheet in dist/ must carry a hash that matches the bytes about to be
# uploaded (the build writes them in `postbuild`; this re-checks, changes nothing). Before any upload.
node bin/sri.mjs --check || die "SRI check failed; nothing was uploaded."

# The local font lab (lab/, `npm run lab`) must never reach the bucket: it holds downloaded font
# files whose web licences are not all cleared. Abort if anything lab-like is in dist/.
lab_hits="$(find dist \( -iname lab -o -path '*/lab/*' \) -print | head -n 5)"
[[ -z "$lab_hits" ]] || die "dist/ contains lab files, refusing to upload:
$lab_hits"

# --- manifest of dist/ ----------------------------------------------------------
# One line per file, "<sha256>  <key>", sorted by key in the C locale. Every file counts, whatever its name (the
# extensionless pages included). Symlinks, other non-regular files and names outside a small safe set (no
# newline, space, quote, percent, ...) are refused, so a manifest line is unambiguous and a key is safe in a URL.
# The manifest hash is the sha256 of the manifest text.
sha256_stdin() { shasum -a 256 | cut -d' ' -f1; }
make_manifest() {   # make_manifest OUTFILE
  local out="$1" key h
  [[ -d dist ]] || die "dist/ is missing"
  [[ -z "$(find dist -type l -print -quit)" ]] || die "dist/ contains a symlink: $(find dist -type l -print | head -n 3 | tr '\n' ' ')"
  [[ -z "$(find dist ! -type f ! -type d -print -quit)" ]] || die "dist/ contains something that is not a regular file"
  : > "$out"
  while IFS= read -r -d '' key; do
    key="${key#./}"
    [[ "$key" =~ ^[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)*$ ]] || die "dist/ has a file name outside [A-Za-z0-9._-/] (or with a newline): $(printf '%q' "$key")"
    h="$(cd dist && shasum -a 256 -- "$key" | cut -d' ' -f1)"
    printf '%s  %s\n' "$h" "$key" >> "$out"
  done < <(cd dist && find . -type f -print0 | LC_ALL=C sort -z)
  [[ -s "$out" ]] || die "dist/ has no files"
}
manifest_hash() { sha256_stdin < "$1"; }

make_manifest "$MANIFEST"
MANIFEST_HASH="$(manifest_hash "$MANIFEST")"
[[ "$MANIFEST_HASH" =~ ^[0-9a-f]{64}$ ]] || die "could not hash the manifest"
echo "manifest: $(wc -l < "$MANIFEST" | tr -d ' ') files, hash $MANIFEST_HASH"
if [[ $LIVE -eq 1 && "$MANIFEST_HASH" != "$APPROVED" ]]; then
  die "the rebuilt dist/ is not the approved one; nothing was uploaded.
  approved manifest hash: $APPROVED
  rebuilt  manifest hash: $MANIFEST_HASH
Run ./deploy.sh (dry run), review it, and approve the new hash."
fi

# Recompute the manifest from dist/ and compare it with the approved hash. $1 says when, for the message.
recheck_manifest() {
  local when="$1" now
  make_manifest "$WORK/manifest.now"
  now="$(manifest_hash "$WORK/manifest.now")"
  if [[ "$now" != "$APPROVED" ]]; then
    diff "$MANIFEST" "$WORK/manifest.now" >&2 || true
    die "dist/ changed $when.
  approved manifest hash: $APPROVED
  current  manifest hash: $now"
  fi
}

# --- upload (no deletes) -----------------------------------------------------
# aws s3 sync guesses content types from file extensions and has no per-file
# header rules, so dist/ is synced in disjoint passes. Each pass filters with
# --exclude/--include. No pass uses --delete: stale objects are removed only in
# the delete phase below, after the new files are live and CloudFront is
# invalidated. Passes run assets first and index.html (in the last pass) last,
# so the new HTML only goes up once everything it references is in the bucket.
# All output is collected in $LOG.
MODE_ARGS=(--dryrun)
if [[ $LIVE -eq 1 ]]; then MODE_ARGS=(); fi

sync_pass() {
  aws s3 sync dist/ "s3://$BUCKET" --no-progress ${MODE_ARGS[@]+"${MODE_ARGS[@]}"} "$@" | tee -a "$LOG"
}

echo
if [[ $LIVE -eq 1 ]]; then
  recheck_manifest "between approval and the first upload (nothing was uploaded)"
  echo "== LIVE upload to s3://$BUCKET =="
else
  echo "== DRY RUN upload to s3://$BUCKET =="
fi

# 1. hashed, immutable assets
sync_pass --exclude '*' --include 'index-*.js' --include 'index-*.css' \
  --cache-control "$IMMUTABLE_CACHE"
# 2. woff2 fonts
sync_pass --exclude '*' --include '*.woff2' \
  --content-type font/woff2 --cache-control "$SHORT_CACHE"
# 3. web manifest
sync_pass --exclude '*' --include '*.webmanifest' \
  --content-type application/manifest+json --cache-control "$SHORT_CACHE"
# 4. TrueType fonts (lowercase .ttf and uppercase .TTF)
sync_pass --exclude '*' --include '*.ttf' --include '*.TTF' \
  --content-type font/ttf --cache-control "$SHORT_CACHE"
# 5. text files (the font licence text is UTF-8 and has a non-ASCII character), with an explicit charset
sync_pass --exclude '*' --include '*.txt' \
  --content-type 'text/plain; charset=utf-8' --cache-control "$SHORT_CACHE"
# 6. extensionless files at the top of dist/ (none today; the legal pages that used to be here are now a 301 to
#    djedworks.com): CloudFront has no rewrite and serves /name from the object "name", and such an object needs an
#    explicit content type. Found by name in dist/; with none, the pass is skipped.
LEGAL_INCLUDES=(); LEGAL_EXCLUDES=()
while IFS= read -r f; do
  if [[ -n "$f" ]]; then LEGAL_INCLUDES+=(--include "$f"); LEGAL_EXCLUDES+=(--exclude "$f"); fi
done < <(cd dist && find . -maxdepth 1 -type f ! -name '*.*' | sed 's#^\./##' | LC_ALL=C sort)
if [[ ${#LEGAL_INCLUDES[@]} -gt 0 ]]; then
  sync_pass --exclude '*' "${LEGAL_INCLUDES[@]}" \
    --content-type 'text/html; charset=utf-8' --cache-control "$SHORT_CACHE"
fi
# 7. everything else (index.html, images, ...), short cache. Last on purpose.
sync_pass \
  --exclude 'index-*.js' --exclude 'index-*.css' --exclude '*.woff2' \
  --exclude '*.webmanifest' --exclude '*.ttf' --exclude '*.TTF' --exclude '*.txt' \
  ${LEGAL_EXCLUDES[@]+"${LEGAL_EXCLUDES[@]}"} \
  --cache-control "$SHORT_CACHE"

if [[ $LIVE -eq 1 ]]; then
  recheck_manifest "during the upload (some files may be uploaded; invalidation and deletion were skipped)"
fi

# --- stale objects -----------------------------------------------------------
# Prints the keys to delete: bucket keys that are not in dist/, except hashed
# index-*.js/css modified within KEEP_HASHED_SECONDS (the previous deploy's
# pair). Why a time window and not "what the old index.html referenced": it
# needs no extra fetch or HTML parsing before the upload, and it also covers
# pages cached from an even older deploy if two deploys land in one day. The
# cost is that a deploy may leave up to a day's worth of hashed files, which the
# next deploy after that cleans up. S3 LastModified is always UTC, so
# the cutoff is built in UTC and compared as an ISO-8601 string. BSD date
# (macOS) and GNU date format epoch seconds differently, hence the fallback.
stale_keys() {
  local cutoff now
  now="$(date +%s)"
  cutoff="$(date -u -r $((now - KEEP_HASHED_SECONDS)) +%Y-%m-%dT%H:%M:%S 2>/dev/null \
    || date -u -d "@$((now - KEEP_HASHED_SECONDS))" +%Y-%m-%dT%H:%M:%S)"
  local dist_keys bucket_lines
  dist_keys="$(cd dist && find . -type f | sed 's#^\./##' | LC_ALL=C sort)"
  bucket_lines="$(aws s3api list-objects-v2 --bucket "$BUCKET" \
    --query 'Contents[].[Key,LastModified]' --output text | tr -d '\r')"
  local key modified
  while IFS=$'\t' read -r key modified; do
    [[ -n "$key" && "$key" != "None" ]] || continue
    if grep -q -x -F -- "$key" <<< "$dist_keys"; then continue; fi
    if [[ "$key" =~ ^index-[^/]*\.(js|css)$ && "${modified:0:19}" > "$cutoff" ]]; then
      echo "keep (recent hashed file): $key" >&2
      continue
    fi
    printf '%s\n' "$key"
  done <<< "$bucket_lines"
}

delete_stale() {
  local keys=() k
  while IFS= read -r k; do
    if [[ -n "$k" ]]; then keys+=("$k"); fi
  done < <(stale_keys)
  echo
  if [[ ${#keys[@]} -eq 0 ]]; then
    echo "no stale objects to delete."
    return 0
  fi
  if [[ $LIVE -eq 0 ]]; then
    echo "== would delete ${#keys[@]} stale object(s) (dry run) =="
    for k in "${keys[@]}"; do echo "would delete: s3://$BUCKET/$k"; done
    return 0
  fi
  echo "== deleting ${#keys[@]} stale object(s) =="
  for k in "${keys[@]}"; do aws s3 rm "s3://$BUCKET/$k"; done
}

if [[ $LIVE -eq 0 ]]; then
  delete_stale
  echo
  echo "Dry run only; nothing was changed."
  echo
  echo "== manifest of dist/ =="
  cat "$MANIFEST"
  echo
  echo "To upload exactly this build, run:"
  echo "./deploy.sh --live $MANIFEST_HASH"
  exit 0
fi

# --- CloudFront invalidation -------------------------------------------------
echo
echo "== CloudFront invalidation =="
DIST_ID=""
if command -v terraform >/dev/null 2>&1; then
  # same AWS_PROFILE as above: the role may read the state key inkhk3.org/*
  DIST_ID="$(terraform output -raw cloudfront_distribution_id 2>/dev/null || true)"
fi
if [[ ! "$DIST_ID" =~ ^[A-Z0-9]+$ ]]; then
  DIST_ID="$(aws cloudfront list-distributions \
    --query "DistributionList.Items[?Aliases.Items && contains(Aliases.Items, '$ALIAS')].Id | [0]" \
    --output text 2>/dev/null || true)"
fi
if [[ -z "$DIST_ID" || "$DIST_ID" == "None" ]]; then
  die "upload done, but could not find the CloudFront distribution for $ALIAS; invalidate manually. Stale objects were NOT deleted."
fi

# Changed keys come from the upload output: "upload: dist/KEY to s3://BUCKET/KEY".
# Progress lines end in \r, not \n, and can prefix an upload: line; turn every
# \r into a newline and drop everything before "upload:" so none hide.
changed_lines() {
  tr '\r' '\n' < "$1" | sed -n -E 's#^.*(upload|delete): #\1: #p'
}
extract_paths() {
  local lines
  lines="$(changed_lines "$1")"
  {
    printf '%s\n' "$lines" | sed -n -E "s#^upload: dist/(.*) to s3://$BUCKET/.*#/\1#p; s#^delete: s3://$BUCKET/(.*)#/\1#p"
    # index.html is also served at the root
    if grep -q -E "index\.html" <<< "$lines"; then echo "/"; fi
  } | sort -u
}

PATHS=()
while IFS= read -r p; do
  if [[ -n "$p" ]]; then PATHS+=("$p"); fi
done < <(extract_paths "$LOG")

if [[ ${#PATHS[@]} -eq 0 ]]; then
  echo "nothing uploaded; no invalidation needed."
else
  if [[ ${#PATHS[@]} -gt $MAX_INVALIDATION_PATHS ]]; then
    echo "${#PATHS[@]} changed paths (more than $MAX_INVALIDATION_PATHS); invalidating /*"
    PATHS=("/*")
  fi
  echo "invalidating: ${PATHS[*]}"
  INVALIDATION_ID="$(aws cloudfront create-invalidation --distribution-id "$DIST_ID" --paths "${PATHS[@]}" \
    --query 'Invalidation.Id' --output text)"
  echo "invalidation $INVALIDATION_ID created; waiting for it to complete..."
  aws cloudfront wait invalidation-completed --distribution-id "$DIST_ID" --id "$INVALIDATION_ID"
  echo "invalidation $INVALIDATION_ID completed."
fi

# --- live check ----------------------------------------------------------------
# Fetch every manifest key from the public site and compare the bytes with the manifest. No redirects are followed,
# the status must be 200, and the response is requested unencoded (identity), so the hash is of the file itself.
# Any problem stops the deploy before the delete phase. Runs even when nothing was uploaded.
url_encode() {   # percent-encode everything except unreserved characters and "/"
  local s="$1" out="" c i
  for ((i = 0; i < ${#s}; i++)); do
    c="${s:i:1}"
    case "$c" in
      [A-Za-z0-9._~/-]) out+="$c" ;;
      *) out+="$(printf '%%%02X' "'$c")" ;;
    esac
  done
  printf '%s' "$out"
}

# curl runs with -q (no ~/.curlrc) and without proxy, CA or config variables from the caller's environment.
unset HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy CURL_HOME CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR

live_check() {
  local expected key path url code rc actual bad=0 n=0 fetches=0 body="$WORK/body" p
  while IFS= read -r line; do
    expected="${line%%  *}"; key="${line#*  }"
    n=$((n + 1))
    for p in "$key" "/"; do
      if [[ "$p" == "/" ]]; then
        [[ "$key" == "index.html" ]] || continue
        path=""
      else
        path="$(url_encode "$key")"
      fi
      url="https://$LIVE_HOST/$path"
      fetches=$((fetches + 1))
      rm -f "$body"
      rc=0
      code="$(curl -q --silent --show-error --output "$body" --write-out '%{http_code}' \
        --proto '=https' --connect-timeout 10 --max-time 60 --retry 2 --retry-delay 2 \
        --header 'Accept-Encoding: identity' -- "$url" 2>"$WORK/curl.err")" || rc=$?
      if [[ $rc -ne 0 ]]; then
        echo "LIVE CHECK: $url ($key): curl failed (exit $rc): $(head -n 1 "$WORK/curl.err")" >&2; bad=$((bad + 1)); continue
      fi
      if [[ "$code" != "200" ]]; then
        echo "LIVE CHECK: $url ($key): HTTP status $code, expected 200" >&2; bad=$((bad + 1)); continue
      fi
      if [[ ! -f "$body" ]]; then
        echo "LIVE CHECK: $url ($key): HTTP 200 but no body was written" >&2; bad=$((bad + 1)); continue
      fi
      actual="$(shasum -a 256 -- "$body" | cut -d' ' -f1)"
      if [[ "$actual" != "$expected" ]]; then
        echo "LIVE CHECK: $url ($key): expected sha256 $expected, actual $actual" >&2; bad=$((bad + 1))
      fi
    done
  done < "$MANIFEST"
  if [[ $bad -ne 0 ]]; then
    echo "LIVE CHECK FAILED: $bad of $fetches fetches did not match the manifest $MANIFEST_HASH. Nothing was deleted." >&2
    exit 1
  fi
  echo "LIVE CHECK OK: $n files ($fetches URLs) at https://$LIVE_HOST match manifest $MANIFEST_HASH"
}
echo
echo "== live check =="
live_check

# --- delete phase ------------------------------------------------------------
# Only now is it safe: the new index.html is live everywhere, so nothing but
# very old cached copies still point at the stale objects. Deleted keys are not
# invalidated: nothing references them.
delete_stale
echo "Deployed."

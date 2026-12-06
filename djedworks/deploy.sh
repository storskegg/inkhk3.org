#!/usr/bin/env bash
# Publish djedworks/site/ to djedworks.com: S3 upload, CloudFront invalidation, stale-key cleanup.
#   djedworks/deploy.sh                 dry run: every check, no upload, no invalidation, no delete; prints the manifest
#                                       of the upload set, its hash, and the exact --live command to run next
#   djedworks/deploy.sh --live <hash>   publish, only if the upload set still has that manifest hash (64 hex)
# Separate from the inkhk3.org deploy.sh on purpose: the bucket, alias and role are constants below and cannot be
# set from the environment or the command line. Runs only as the role web-djedworks-deploy (profile of the same name).
# Order: upload assets, index.html last; invalidate and wait; only then delete stale keys (listed first, at most 20).
# Works with macOS bash 3.2.
set -euo pipefail

# --- constants (never read from the environment) ------------------------------------------------------------
BUCKET="static-site-djedworks-com"
ALIAS="djedworks.com"
WWW_ALIAS="www.djedworks.com"
ROLE_NAME="web-djedworks-deploy"
PROFILE="web-djedworks-deploy"
ACCOUNT_ID="076479453187"
CACHE_CONTROL="public, max-age=300"
MAX_STALE=20
# The holding page must say noindex. Set to 0 only when the real site goes live and should be indexed.
REQUIRE_NOINDEX=1

LIVE=0
APPROVED=""
if [[ $# -eq 0 ]]; then
  :
elif [[ $# -eq 2 && "$1" == "--live" && "$2" =~ ^[0-9a-f]{64}$ ]]; then
  LIVE=1
  APPROVED="$2"
else
  echo "usage: $0 | $0 --live <64-hex manifest hash from the dry run>" >&2
  exit 2
fi

die() { echo "error: $*" >&2; exit 1; }

# Refuse to run unless every constant is exactly the djedworks one and nothing mentions inkhk3.
guard() {
  [[ "$BUCKET" == "static-site-djedworks-com" ]] || die "guard: bucket is not static-site-djedworks-com"
  [[ "$ALIAS" == "djedworks.com" ]] || die "guard: alias is not djedworks.com"
  [[ "$WWW_ALIAS" == "www.djedworks.com" ]] || die "guard: www alias is not www.djedworks.com"
  [[ "$ROLE_NAME" == "web-djedworks-deploy" && "$PROFILE" == "web-djedworks-deploy" ]] || die "guard: role or profile is not web-djedworks-deploy"
  [[ "$ACCOUNT_ID" == "076479453187" ]] || die "guard: wrong account id"
  local v
  for v in "$BUCKET" "$ALIAS" "$WWW_ALIAS" "$ROLE_NAME" "$PROFILE"; do
    case "$v" in *inkhk3*) die "guard: '$v' mentions inkhk3" ;; esac
  done
}
guard

# --- aws: one profile, no inherited credentials -----------------------------------------------------------------
command -v aws >/dev/null 2>&1 || die "aws CLI not found."
# Drop every inherited AWS_* variable (credentials, endpoints, config and CA files, region, FIPS, role and token
# settings): the profile supplies everything. Then set only the three below.
for v in $(env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done
export AWS_PROFILE="$PROFILE"
export AWS_PAGER=""
export AWS_IGNORE_CONFIGURED_ENDPOINT_URLS=true

guard
aws configure list-profiles | grep -qx -- "$PROFILE" \
  || die "AWS profile '$PROFILE' is not configured (see djedworks/README.md, first apply, step 4)."

IDENT="$(aws sts get-caller-identity --query '[Account,Arn]' --output text 2>/dev/null)" \
  || die "could not get AWS credentials for profile '$PROFILE'. If the source profile's session expired, run 'aws login'."
IDENT_ACCOUNT="${IDENT%%$'\t'*}"
IDENT_ARN="${IDENT#*$'\t'}"
[[ "$IDENT_ACCOUNT" == "$ACCOUNT_ID" ]] || die "wrong AWS account: $IDENT_ACCOUNT (expected $ACCOUNT_ID)."
ARN_PREFIX="arn:aws:sts::${ACCOUNT_ID}:assumed-role/${ROLE_NAME}/"
if [[ "$IDENT_ARN" != "$ARN_PREFIX"?* || "${IDENT_ARN#"$ARN_PREFIX"}" == */* ]]; then
  die "expected ${ARN_PREFIX}<session>, but the caller is $IDENT_ARN."
fi
echo "using AWS identity $IDENT_ARN"

# --- the distribution: exactly one for the alias, and it is the djedworks one ---------------------------------
guard
DIST_IDS="$(aws cloudfront list-distributions \
  --query "DistributionList.Items[?Aliases.Items && contains(Aliases.Items, '$ALIAS')].Id" --output text | tr -d '\r')"
DIST_IDS="${DIST_IDS//$'\t'/ }"
case "$DIST_IDS" in "" | None) die "no CloudFront distribution has the alias $ALIAS." ;; esac
case "$DIST_IDS" in *" "*) die "more than one distribution has the alias $ALIAS: $DIST_IDS" ;; esac
DIST_ID="$DIST_IDS"
[[ "$DIST_ID" =~ ^E[A-Z0-9]+$ ]] || die "unexpected distribution id '$DIST_ID'."
[[ "$DIST_ID" != "E2VZAEHG902MOO" ]] || die "guard: that is the inkhk3.org distribution."

ALIASES="$(aws cloudfront list-distributions \
  --query "DistributionList.Items[?Id=='$DIST_ID'].Aliases.Items[]" --output text | tr -d '\r' | tr '\t' '\n' | LC_ALL=C sort)"
[[ "$ALIASES" == "$ALIAS"$'\n'"$WWW_ALIAS" ]] \
  || die "distribution $DIST_ID aliases are not exactly $ALIAS and $WWW_ALIAS: $(printf '%s' "$ALIASES" | tr '\n' ' ')"

ORIGINS="$(aws cloudfront list-distributions \
  --query "DistributionList.Items[?Id=='$DIST_ID'].Origins.Items[].DomainName" --output text | tr -d '\r' | tr '\t' '\n')"
case "$ORIGINS" in *$'\n'*) die "distribution $DIST_ID has more than one origin." ;; esac
[[ "$ORIGINS" =~ ^static-site-djedworks-com\.s3\.[a-z0-9-]+\.amazonaws\.com$ ]] \
  || die "distribution $DIST_ID origin is not the $BUCKET bucket: '$ORIGINS'."
echo "distribution $DIST_ID: aliases and origin check out"

# --- build the upload set in a temp dir ---------------------------------------------------------------------------
SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/site"
[[ -d "$SRC" ]] || die "$SRC is missing."
TMP="$(mktemp -d "${TMPDIR:-/tmp}/djedworks-deploy.XXXXXX")"
[[ -n "$TMP" && -d "$TMP" ]] || die "could not create a temp dir."
trap 'rm -rf "$TMP"' EXIT
DIST="$TMP/dist"
mkdir "$DIST"
cp -R -P "$SRC/." "$DIST/"

content_type() {
  case "$1" in
    *.html) echo 'text/html; charset=utf-8' ;;
    *.css) echo 'text/css; charset=utf-8' ;;
    *) return 1 ;;
  esac
}

[[ -z "$(find "$DIST" -mindepth 1 -type l -print -quit)" ]] || die "refusing symlinks in site/."
[[ -z "$(find "$DIST" -mindepth 1 ! -type f ! -type d -print -quit)" ]] || die "refusing special files in site/."
[[ -z "$(find "$DIST" -mindepth 1 -name '.*' -print -quit)" ]] || die "refusing dotfiles in site/."
[[ -f "$DIST/index.html" ]] || die "site/index.html is missing."

KEYS=""
while IFS= read -r key; do
  [[ "$key" =~ ^[A-Za-z0-9._/-]+$ ]] || die "refusing unexpected file name: $key"
  case "$key" in *[Ii][Nn][Kk][Hh][Kk]3* | *[Ll][Ll][Cc]*) die "refusing file name with LLC or inkhk3: $key" ;; esac
  content_type "$key" >/dev/null || die "refusing unexpected file type: $key (allowed: .html, .css)"
  KEYS="${KEYS}${key}"$'\n'
done < <(cd "$DIST" && find . -type f | sed 's#^\./##' | LC_ALL=C sort)

if grep -rIl -F -e '{{' -e '}}' -e '[PROVIDER]' -e '[WORDING' "$DIST" >/dev/null; then
  die "placeholder text ({{ }}, [PROVIDER], [WORDING) found in site/."
fi
if grep -rIl -i -w -e 'llc' "$DIST" >/dev/null || grep -rIl -i -e 'inkhk3' "$DIST" >/dev/null; then
  die "site/ mentions LLC or inkhk3; the wording is not approved."
fi
if [[ "$REQUIRE_NOINDEX" == 1 ]] && ! grep -q -F '<meta name="robots" content="noindex">' "$DIST/index.html"; then
  die "index.html lacks <meta name=\"robots\" content=\"noindex\"> (REQUIRE_NOINDEX)."
fi
echo "upload set ok:"
printf '%s' "$KEYS" | sed 's/^/  /'

# --- manifest: sorted "<sha256>  <key>" lines; the manifest hash is the sha256 of those lines ----------------------
sha256_file() { shasum -a 256 "$1" | cut -d' ' -f1; }
MANIFEST=""
MANIFEST_HASH=""
make_manifest() {
  local k
  MANIFEST=""
  while IFS= read -r k; do
    [[ -n "$k" ]] || continue
    MANIFEST="${MANIFEST}$(sha256_file "$DIST/$k")  ${k}"$'\n'
  done <<< "$KEYS"
  MANIFEST_HASH="$(printf '%s' "$MANIFEST" | shasum -a 256 | cut -d' ' -f1)"
}
# Re-check the temp dist against the manifest made at the start (before the first upload and after the last).
verify_manifest() {
  local before="$MANIFEST_HASH"
  make_manifest
  [[ "$MANIFEST_HASH" == "$before" ]] || die "the upload set changed $1 (manifest hash $before, now $MANIFEST_HASH)."
}
make_manifest
if [[ $LIVE -eq 1 && "$MANIFEST_HASH" != "$APPROVED" ]]; then
  die "the upload set is not the approved one. approved: $APPROVED  upload set: $MANIFEST_HASH  (nothing was changed; run the dry run again)"
fi

# --- stale keys: in the bucket, not in the upload set; listed first, refuse over the limit ---------------------------
STALE=""
compute_stale() {
  guard
  local listing k
  listing="$(aws s3api list-objects-v2 --bucket "$BUCKET" --query 'Contents[].[Key]' --output text | tr -d '\r')"
  STALE=""
  while IFS= read -r k; do
    [[ -n "$k" && "$k" != "None" ]] || continue
    if printf '%s' "$KEYS" | grep -q -x -F -- "$k"; then continue; fi
    [[ "$k" =~ ^[A-Za-z0-9._/-]+$ ]] || die "refusing to handle odd bucket key: $k"
    STALE="${STALE}${k}"$'\n'
  done <<< "$listing"
  local n
  n="$(printf '%s' "$STALE" | grep -c . || true)"
  if [[ "$n" -gt "$MAX_STALE" ]]; then
    die "$n stale objects would be deleted (limit $MAX_STALE); nothing was changed beyond this point. Look at the bucket by hand."
  fi
}

list_stale() {
  if [[ -z "$STALE" ]]; then echo "no stale objects."; return 0; fi
  echo "stale objects ($(printf '%s' "$STALE" | grep -c .)):"
  printf '%s' "$STALE" | sed "s#^#  s3://$BUCKET/#"
}

echo
compute_stale
if [[ $LIVE -eq 0 ]]; then
  echo "== DRY RUN: would upload to s3://$BUCKET (content type and cache-control '$CACHE_CONTROL'), index.html last =="
  printf '%s' "$KEYS" | grep -v '^index\.html$' | sed 's#^#  would upload: #' || true
  echo "  would upload: index.html"
  echo "would invalidate /* on $DIST_ID, wait, then delete the stale objects:"
  list_stale
  echo
  echo "manifest:"
  printf '%s' "$MANIFEST"
  echo "manifest hash: $MANIFEST_HASH"
  echo "Dry run only; nothing was changed. To publish exactly this upload set, run:"
  echo "djedworks/deploy.sh --live $MANIFEST_HASH"
  exit 0
fi

# --- live: upload (assets first, index.html last, no deletes) ---------------------------------------------------------
echo "== LIVE upload to s3://$BUCKET =="
list_stale
verify_manifest "before the first upload"
upload() {
  guard
  local key="$1"
  aws s3 cp "$DIST/$key" "s3://$BUCKET/$key" --no-progress \
    --content-type "$(content_type "$key")" --cache-control "$CACHE_CONTROL" \
    || die "upload of $key failed; nothing was invalidated or deleted."
}
while IFS= read -r key; do
  [[ -n "$key" && "$key" != "index.html" ]] || continue
  upload "$key"
done <<< "$KEYS"
upload "index.html"
verify_manifest "during the upload; nothing was invalidated or deleted"

# --- invalidate and wait ------------------------------------------------------------------------------------------------
echo "== CloudFront invalidation =="
INV_ID="$(aws cloudfront create-invalidation --distribution-id "$DIST_ID" --paths '/*' \
  --query 'Invalidation.Id' --output text)" || die "invalidation failed; stale objects were NOT deleted."
echo "invalidation $INV_ID created; waiting..."
aws cloudfront wait invalidation-completed --distribution-id "$DIST_ID" --id "$INV_ID" \
  || die "waiting for invalidation $INV_ID failed; stale objects were NOT deleted."
echo "invalidation $INV_ID completed."

# --- live check: what the site serves is exactly the manifest -------------------------------------------------------------
# Plain https to the constant host, no redirects followed, identity encoding, no inherited proxy or curl config.
live_check() {
  local k path want got code rc n=0 bad=0 body="$TMP/body" v
  for v in HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy CURL_HOME CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR; do unset "$v"; done
  while IFS= read -r k; do
    [[ -n "$k" ]] || continue
    for path in "$k" "/"; do
      [[ "$path" != "/" || "$k" == "index.html" ]] || continue
      n=$((n + 1))
      want="$(sha256_file "$DIST/$k")"
      rc=0
      rm -f "$body"   # curl may not create or truncate -o on an empty 200; never compare a leftover body
      code="$(curl -q -sS -H 'Accept-Encoding: identity' --max-time 20 --connect-timeout 10 --retry 2 --retry-delay 1 \
        -o "$body" -w '%{http_code}' "https://$ALIAS/$([[ "$path" == "/" ]] || printf '%s' "$path")" 2>/dev/null)" || rc=$?
      if [[ $rc -ne 0 ]]; then
        echo "bad: $path expected $want got curl error $rc"; bad=$((bad + 1)); continue
      fi
      if [[ "$code" != "200" ]]; then
        echo "bad: $path expected $want got status $code"; bad=$((bad + 1)); continue
      fi
      if [[ ! -f "$body" ]]; then
        echo "bad: $path expected $want got no body"; bad=$((bad + 1)); continue
      fi
      got="$(sha256_file "$body")"
      if [[ "$got" != "$want" ]]; then
        echo "bad: $path expected $want got $got"; bad=$((bad + 1))
      fi
    done
  done <<< "$KEYS"
  if [[ $bad -ne 0 ]]; then
    echo "LIVE CHECK FAILED: $bad of $n fetches differ from the manifest; nothing was deleted."
    exit 1
  fi
  echo "live check ok: $n fetches match manifest $MANIFEST_HASH"
}
echo "== live check =="
live_check

# --- delete stale keys ------------------------------------------------------------------------------------------------------
echo "== stale objects =="
compute_stale
list_stale
while IFS= read -r k; do
  [[ -n "$k" ]] || continue
  guard
  aws s3api delete-object --bucket "$BUCKET" --key "$k" >/dev/null || die "delete of $k failed."
  echo "deleted: s3://$BUCKET/$k"
done <<< "$STALE"

echo "Deployed. More checks by hand:"
echo "  curl -sI https://$ALIAS/ | head -n 12"
echo "  curl -sI https://$WWW_ALIAS/ | head -n 12      # expect a 302 to https://$ALIAS/"
echo "  curl -s https://$ALIAS/ | grep -c noindex"

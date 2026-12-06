#!/usr/bin/env bash
# Fake `aws` for deploy.test.sh. Logs every call (with the AWS_* variables it saw) to $FAKE_AWS_LOG, never touches
# the network. Behaviour is set by FAKE_* variables; an unknown call fails, so the test notices new calls.
echo "AWS_PROFILE=${AWS_PROFILE:-} :: aws $*" >> "$FAKE_AWS_LOG"
env | sed -n 's/^\(AWS_[A-Za-z0-9_]*\)=.*/\1/p' | LC_ALL=C sort | tr '\n' ' ' | sed 's/^/ENVNAMES: /' >> "${FAKE_AWS_LOG}.env"
echo >> "${FAKE_AWS_LOG}.env"
echo "aws $*" >> "${FAKE_AWS_LOG}.seq"
# FAKE_TAMPER_BEFORE: change the temp dist at the first bucket listing (before the first upload);
# FAKE_TAMPER_AFTER: change index.html right after it was uploaded (the last upload).
if [[ -n "${FAKE_TAMPER_BEFORE:-}" && "$1 $2" == "s3api list-objects-v2" ]]; then
  for f in "${TMPDIR:-/tmp}"/djedworks-deploy.*/dist/style.css; do echo tampered >> "$f"; done
fi
if [[ -n "${FAKE_TAMPER_AFTER:-}" && "$1 $2" == "s3 cp" && "$3" == */index.html ]]; then echo tampered >> "$3"; fi
args=" $* "
case "$1 $2" in
  "configure list-profiles") echo "${FAKE_PROFILES-web-djedworks-deploy}" ;;
  "sts get-caller-identity")
    [[ -z "${FAKE_STS_FAIL:-}" ]] || { echo "fake-aws: could not load credentials" >&2; exit 255; }
    printf '%s\t%s\n' "${FAKE_ACCOUNT-076479453187}" "${FAKE_ARN-arn:aws:sts::076479453187:assumed-role/web-djedworks-deploy/fake-session}" ;;
  "cloudfront list-distributions")
    case "$args" in
      *"].Origins.Items"*) printf '%s\n' "${FAKE_ORIGINS-static-site-djedworks-com.s3.us-east-2.amazonaws.com}" ;;
      *"].Aliases.Items[]"*) printf '%s\n' "${FAKE_ALIASES-djedworks.com	www.djedworks.com}" ;;
      *"contains(Aliases.Items"*) printf '%s\n' "${FAKE_DISTS-EDJEDFAKE1}" ;;
      *) echo "fake-aws: unhandled list-distributions query: $*" >&2; exit 1 ;;
    esac ;;
  "s3 cp")
    case "$args" in *"${FAKE_FAIL_CP:-@@none@@}"*) echo "fake-aws: upload failed" >&2; exit 1 ;; esac
    echo "upload: $3 to $4" ;;
  "s3api list-objects-v2")
    if [[ -z "${FAKE_BUCKET_KEYS-index.html}" ]]; then echo None; else printf '%s\n' ${FAKE_BUCKET_KEYS-index.html}; fi ;;
  "s3api delete-object") ;;
  "cloudfront create-invalidation") echo I2FAKEINVALIDATION ;;
  "cloudfront wait") exit 0 ;;
  *) echo "fake-aws: unhandled: $*" >&2; exit 1 ;;
esac

#!/usr/bin/env bash
# Fake `curl` for test/deploy-proof.sh and test/deploy-order.sh: serves files from ./dist (the working directory is the
# repo root, as for deploy.sh) for https://inkhk3.org/<path> only; any other host fails like an unreachable network.
# Logs one line per call to $FAKE_AWS_LOG: "curl <all args>". FAKE_CURL_MODE (default ok) makes it misbehave:
#   flip      one byte of the body of /terms is changed
#   notfound  /privacy answers 404
#   curlerr   /terms fails with curl exit 28 (timeout)
#   nobody    /terms answers 200 and does not touch the -o file
#   nobodyroot / answers 200 and does not touch the -o file
#   redirect  /terms answers 301 (served as 200 only if the caller follows redirects with -L / --location)
echo "curl $*" >> "$FAKE_AWS_LOG"
# inherited curl configuration must have been removed by the caller: log any that reached us
for v in HTTP_PROXY HTTPS_PROXY ALL_PROXY http_proxy https_proxy all_proxy CURL_HOME CURL_CA_BUNDLE SSL_CERT_FILE SSL_CERT_DIR; do
  [[ -z "${!v+x}" ]] || echo "fakeenv $v reached curl" >> "$FAKE_AWS_LOG"
done
out=""; wfmt=""; url=""; follow=0; enc_ok=0
while [[ $# -gt 0 ]]; do
  case "$1" in
    -o|--output) out="$2"; shift ;;
    -w|--write-out) wfmt="$2"; shift ;;
    -L|--location) follow=1 ;;
    -H|--header) [[ "$2" == "Accept-Encoding: identity" ]] && enc_ok=1; shift ;;
    --max-time|--connect-timeout|--retry|--retry-delay|--proto) shift ;;
    https://*|http://*) url="$1" ;;
  esac
  shift
done
fin() { [[ "$wfmt" == '%{http_code}' ]] && printf '%s' "$1"; exit "${2:-0}"; }
case "$url" in https://inkhk3.org/*) ;; *) echo "curl: (6) Could not resolve host: ${url:-none}" >&2; fin 000 6 ;; esac
[[ $enc_ok == 1 ]] || { echo "fake-curl: missing identity encoding header" >&2; fin 000 2; }
path="${url#https://inkhk3.org/}"
path="${path%%\?*}"
# percent-decode
dec="$(printf '%s' "$path" | sed -e 's/%\([0-9A-Fa-f][0-9A-Fa-f]\)/\\x\1/g')"
key="$(printf '%b' "$dec")"
isroot=0; [[ -z "$key" ]] && { key=index.html; isroot=1; }
mode="${FAKE_CURL_MODE:-ok}"
if [[ "$mode" == curlerr && "$key" == terms ]]; then echo "curl: (28) Operation timed out" >&2; fin 000 28; fi
if [[ "$mode" == nobody && "$key" == terms ]]; then fin 200; fi
if [[ "$mode" == nobodyroot && $isroot == 1 ]]; then fin 200; fi
if [[ "$mode" == redirect && "$key" == terms && $follow == 0 ]]; then : > "$out"; fin 301; fi
if [[ "$mode" == notfound && "$key" == privacy ]]; then echo "not found" > "$out"; fin 404; fi
[[ -f "dist/$key" ]] || { echo "not found" > "$out"; fin 404; }
cp "dist/$key" "$out"
if [[ "$mode" == flip && "$key" == terms ]]; then printf 'X' >> "$out"; fi
fin 200

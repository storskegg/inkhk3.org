#!/usr/bin/env bash
# Fake `curl` for deploy.test.sh: serves the files of $FAKE_SITE_DIR as https://djedworks.com/<path>, writes the body to
# the -o file and prints the -w status. Logs every call to $FAKE_AWS_LOG.curl, the sequence to $FAKE_AWS_LOG.seq, and
# the proxy/curl-config variables it was given to $FAKE_AWS_LOG.curlenv. FAKE_CURL_BAD_PATH (a path, or "/" for the root)
# plus FAKE_CURL_KIND (hash|404|redirect|error|empty200: prints 200 and leaves the -o file untouched) break one URL. Never touches the network.
echo "curl $*" >> "$FAKE_AWS_LOG.curl"
echo "curl $*" >> "$FAKE_AWS_LOG.seq"
env | sed -n -E 's/^((HTTPS?|ALL|NO)_PROXY|(https?|all|no)_proxy|CURL_[A-Z_]*|SSL_CERT_[A-Z]*)=.*/\1/p' >> "$FAKE_AWS_LOG.curlenv"
out=""; url=""; prev=""
for a in "$@"; do
  [[ "$prev" == "-o" ]] && out="$a"
  prev="$a"; url="$a"
done
path="${url#https://djedworks.com/}"
[[ "$url" == https://djedworks.com/* && -n "$out" ]] || { echo "fake-curl: unexpected call" >&2; exit 2; }
key="$path"; [[ -n "$key" ]] || key="index.html"
badpath="${FAKE_CURL_BAD_PATH-@@none@@}"; [[ "$badpath" == "/" ]] && badpath=""
if [[ "$path" == "$badpath" ]]; then
  case "${FAKE_CURL_KIND:-}" in
    hash) echo tampered > "$out"; printf 200; exit 0 ;;
    empty200) printf 200; exit 0 ;;
    404) : > "$out"; printf 404; exit 0 ;;
    redirect) : > "$out"; printf 302; exit 0 ;;
    error) echo "curl: (28) timed out" >&2; exit 28 ;;
  esac
fi
if [[ -f "${FAKE_SITE_DIR:-/nonexistent}/$key" ]]; then cp "$FAKE_SITE_DIR/$key" "$out"; printf 200; else : > "$out"; printf 404; fi

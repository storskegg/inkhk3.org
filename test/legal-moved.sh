#!/usr/bin/env bash
# The five legal pages of inkhk3.org are "moved" pages. Builds them into a scratch dir with bin/legal.mjs and checks each:
# it exists, links to https://djedworks.com/<slug>, has the noindex meta and the canonical link, no inline style or
# script, no meta refresh. Needs no vite build.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
export PATH="$HOME/.nvm/versions/node/v26.13.0/bin:$PATH"
fail=0
check() { if eval "$2"; then echo "ok   - $1"; else echo "FAIL - $1"; fail=1; fi; }
D="$(mktemp -d)"; trap 'rm -rf "$D"' EXIT
node bin/legal.mjs --copy "$D" >/dev/null
check "index-legal.css is written" '[[ -s "$D/index-legal.css" ]]'
for pair in terms:'Terms of Use' privacy:'Privacy Notice' cookies:'Cookie Statement' refunds:'Refund Policy' legal:'Legal Notice'; do
  s="${pair%%:*}"; t="${pair#*:}"; f="$D/$s"
  check "$s: exists" '[[ -f "$f" ]]'
  check "$s: title says it has moved" 'grep -q "<title>$t has moved" "$f" && grep -q "<h1>$t has moved</h1>" "$f"'
  check "$s: links to djedworks.com/$s" 'grep -q "<a href=\"https://djedworks.com/$s\">djedworks.com/$s</a>" "$f"'
  check "$s: canonical link" 'grep -q "<link rel=\"canonical\" href=\"https://djedworks.com/$s\">" "$f"'
  check "$s: noindex meta" 'grep -q "<meta name=\"robots\" content=\"noindex\">" "$f"'
  check "$s: link home to /" 'grep -q "<a href=\"/\">inkhk3.org</a>" "$f"'
  check "$s: no inline style or script, no refresh" '! grep -Eqi "<script|<style|[[:space:]]style[[:space:]]*=|http-equiv" "$f"'
done
check "a second run into the same dir refuses to overwrite" '! node bin/legal.mjs --copy "$D" >/dev/null 2>&1'
exit $fail

#!/bin/sh
# Test of .githooks/pre-commit (DJE-536). Builds a temp git repo, installs the hook, stages FAKE secrets and checks the commit is
# refused (and that the output never shows the value). The fakes are put together at run time, so this file holds no literal key.
# Offline; touches nothing but a temp dir.
set -u
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/.." && pwd)
hook=$root/.githooks/pre-commit
fail=0
ok() { echo "ok   - $1"; }
bad() { echo "FAIL - $1"; fail=1; }
[ -x "$hook" ] || { echo "FAIL - $hook missing or not executable"; exit 1; }

tmp=$(mktemp -d "${TMPDIR:-/tmp}/secret-hook.XXXXXX") || exit 1
trap 'rm -rf "$tmp"' EXIT INT TERM HUP
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null GIT_CONFIG_NOSYSTEM=1
r=$tmp/repo; mkdir -p "$r/.githooks"; cp "$hook" "$r/.githooks/pre-commit"; chmod +x "$r/.githooks/pre-commit"
cd "$r" || exit 1
git init -q . && git config user.name t && git config user.email t@t && git config commit.gpgsign false && git config core.hooksPath .githooks
git commit -q --allow-empty -m base || exit 1

# a 20-character string of the given character, a run of N of a character
run() { n=$2; s=; while [ "$n" -gt 0 ]; do s="$s$1"; n=$((n - 1)); done; printf %s "$s"; }
A=$(run A 16); L=$(run x 40); H=$(run a 36); S=$(run 7 12); K=$(run q 24)

# expect_refused <name> <value-to-find-in-output-must-be-absent> <line content>
expect_refused() {
  name=$1; secret=$2; content=$3
  printf 'first line\n%s\n' "$content" > f.txt; git add f.txt
  out=$(git commit -m x 2>&1); rc=$?
  if [ $rc -ne 0 ] && printf %s "$out" | grep -q 'f.txt:2:'; then ok "$name refused with file and line"; else bad "$name was not refused (rc=$rc): $out"; fi
  if printf %s "$out" | grep -qF -- "$secret"; then bad "$name: the output shows the value"; else ok "$name: the output does not show the value"; fi
  git reset -q; rm -f f.txt
}
expect_passes() {
  name=$1; content=$2
  printf '%s\n' "$content" > f.txt; git add f.txt
  out=$(git commit -q -m x 2>&1); rc=$?
  if [ $rc -eq 0 ]; then ok "$name passes"; else bad "$name was refused: $out"; fi
  git reset -q --hard HEAD~1 >/dev/null 2>&1 || git reset -q --hard; rm -f f.txt
}

expect_refused "AWS access key id (AKIA)" "AK""IA$A" "id = AK""IA$A"
expect_refused "AWS access key id (ASIA)" "AS""IA$A" "key: AS""IA$A"
expect_refused "AWS secret access key" "$L" "aws_secret_""access_key = \"$L\""
expect_refused "AWS secret access key (upper-case name, colon)" "$L" "AWS_SECRET_""ACCESS_KEY: $L"
expect_refused "private key header" "BEGIN RSA" "-----BEG""IN RSA PRIVATE KEY-----"
expect_refused "private key header (no type)" "BEGIN PRIVATE" "-----BEG""IN PRIVATE KEY-----"
expect_refused "GitHub token (ghp_)" "gh""p_$H" "t = gh""p_$H"
expect_refused "GitHub token (gho_)" "gh""o_$H" "t = gh""o_$H"
expect_refused "GitHub token (ghu_)" "gh""u_$H" "t = gh""u_$H"
expect_refused "GitHub token (ghs_)" "gh""s_$H" "t = gh""s_$H"
expect_refused "GitHub token (ghr_)" "gh""r_$H" "t = gh""r_$H"
expect_refused "GitHub fine-grained token" "github""_pat_$K" "t = github""_pat_$K"
expect_refused "NODE_AUTH_TOKEN literal" "$S" "NODE_AUTH_""TOKEN=$S"
expect_refused "NODE_AUTH_TOKEN literal (yaml, quoted)" "$S" "NODE_AUTH_""TOKEN: \"$S\""
expect_refused "Slack token" "xo""xb-$S" "t = xo""xb-$S"
expect_refused "Slack token (xoxp)" "xo""xp-$S" "t = xo""xp-$S"
expect_refused "Linear API key" "lin""_api_$K" "t = lin""_api_$K"

expect_passes "clean content" "just some text, a url https://example.com/a and AKIA in prose"
expect_passes "NODE_AUTH_TOKEN from a variable" "NODE_AUTH_""TOKEN=\${NPM_TOKEN}"
expect_passes "NODE_AUTH_TOKEN from a CI secret" "NODE_AUTH_""TOKEN: \${{ secrets.NPM_TOKEN }}"
expect_passes "NODE_AUTH_TOKEN empty" "NODE_AUTH_""TOKEN="
expect_passes "the allow marker" "id = AK""IA$A  # secret-scan: allow (test fixture)"

# only ADDED lines count: a removed secret does not block, and an unchanged old line is not rescanned
printf 'old = AK''IA%s  # secret-scan: allow\n' "$A" > g.txt; git add g.txt; git commit -q -m g || bad "setup"
printf 'old = AK''IA%s  # secret-scan: allow\nnext line\n' "$A" > g.txt; git add g.txt
out=$(git commit -q -m h 2>&1) && ok "a line already committed is not rescanned" || bad "old line rescanned: $out"
printf 'x\n' > g.txt; git add g.txt
out=$(git commit -q -m i 2>&1) && ok "removing a line is fine" || bad "removal refused: $out"
# a file name with a space, and a refused commit leaves the index staged (nothing is committed)
printf 'k = AK''IA%s\n' "$A" > "sp ace.txt"; git add "sp ace.txt"
out=$(git commit -m j 2>&1); rc=$?
[ $rc -ne 0 ] && printf %s "$out" | grep -q 'sp ace.txt:1:' && ok "file name with a space" || bad "space name: rc=$rc $out"
git reset -q; rm -f "sp ace.txt"
# --tree scans tracked files
printf 'k = AK''IA%s\n' "$A" > t.txt; git add t.txt; git -c core.hooksPath=/dev/null commit -q -m t
out=$(sh .githooks/pre-commit --tree 2>&1); rc=$?
[ $rc -ne 0 ] && printf %s "$out" | grep -q 't.txt:1:' && ! printf %s "$out" | grep -qF "$A" && ok "--tree reports file and line, not the value" || bad "tree scan: rc=$rc $out"
exit $fail

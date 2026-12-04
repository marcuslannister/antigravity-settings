#!/usr/bin/env bash
# Self-check for adapt.sh. Needs jq and the codex-settings hooks. Prints "N passed, M failed".
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1
pass=0 fail=0

pre() { jq -cn --arg c "$1" '{toolCall: {name: "run_command", args: {CommandLine: $c}}}' | bash adapt.sh pre; }
check() { # name, output, jq -e expression that the output must satisfy
  if jq -e "$3" >/dev/null 2>&1 <<<"$2"; then pass=$((pass + 1)); else fail=$((fail + 1)); echo "FAIL: $1 -> $2"; fi
}

check "git reset --hard is denied"   "$(pre 'git reset --hard')"  '.decision == "deny"'
check "env dump is denied"           "$(pre 'env')"               '.decision == "deny"'
check "gh read without --json"       "$(pre 'gh pr view 1')"      '.decision == "deny"'
check "harmless command is left to the user" "$(pre 'echo hi')"   '.decision == "ask"'
check "payload without a command"    "$(echo '{}' | bash adapt.sh pre)" '.decision == "ask"'
check "a missing guard denies" \
  "$(CODEX_SETTINGS_HOOKS=/nonexistent pre 'echo hi')" '.decision == "deny" and (.reason | contains("missing"))'
if command -v fd >/dev/null 2>&1; then
  check "find is denied with the fd command named, not rewritten" "$(pre "find . -name '*.md'")" \
    '.decision == "deny" and (.reason | contains("fd --glob")) and (has("overwrite") | not)'
fi

dir=$(mktemp -d)
printf '{"a":1}' > "$dir/t.json"
out=$(jq -cn --arg f "$dir/t.json" '{toolCall: {name: "write_to_file", args: {TargetFile: $f}}}' | bash adapt.sh post)
check "post hook answers {}"         "$out" '. == {}'
[ "$(wc -l < "$dir/t.json")" -gt 1 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL: JSON file not formatted"; }

# A failed edit reports `error`: the file must stay as it was.
printf '{"a":1}' > "$dir/e.json"
out=$(jq -cn --arg f "$dir/e.json" '{toolCall: {name: "write_to_file", args: {TargetFile: $f}}, error: "exit status 1"}' | bash adapt.sh post)
check "post hook answers {} after an error" "$out" '. == {}'
[ "$(wc -l < "$dir/e.json")" -eq 0 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL: JSON file formatted after an error"; }
trash "$dir" 2>/dev/null || true

# An allow rule also allows every option, so these must force a prompt.
for c in 'git grep -Ovim x' 'git -C /r grep -nOvim x' 'git grep --open-files-in-pager=vim x' \
  'git -C /r log --output=/tmp/x' 'git diff --no-index /dev/null /tmp/x' 'git ls-remote --upload-pack=x .' \
  'git push --receive-pack=x origin main' 'git clone -u x /r d' 'git clone -c core.hooksPath=/tmp/h /r d' \
  'git -c alias.x=y x' 'echo hi && git log --output /tmp/x' 'gh issue create -t x --body-file /tmp/x' \
  'gh pr edit 1 -F /tmp/x' 'gh pr comment 1 --delete-last --yes' \
  'git -C clone log --output=/tmp/x' 'git grep --open-files-in-pager=/tmp/x clone .' 'git grep -3Ovim x' \
  'git clone --co=core.hooksPath=/tmp/h /r d' 'git clone --te=/tmp/t /r d' 'git clone --u=/tmp/x /r d' \
  'git ls-remote --u=/tmp/x .' 'git push --e=/tmp/x /r main' 'git -C "/tmp/a b" log --output=/tmp/x' \
  $'git log\t--output=/tmp/x' $'git log \\\n  --output=/tmp/x' 'git rev-list --output=/tmp/x HEAD' \
  'git shortlog --output=/tmp/x HEAD' 'git -C /r blame --output=/tmp/x f'; do
  check "forces a prompt: $c" "$(pre "$c")" '.decision == "force_ask"'
done
for c in 'git push -u origin main' 'git -C /r diff --cached' 'git log --oneline -5' \
  'git -C /r commit -m "docs: the --output flag of git"' 'git clone /r d' 'gh run list --json status' \
  'gh pr create --fill' 'git diff --exit-code' 'git rev-list --count HEAD' 'git log --color=never --oneline' \
  'git status --untracked-files=no' 'git push --set-upstream origin main' 'git fetch --unshallow' \
  'git ls-remote --exit-code origin main' 'git grep -c x' 'git log -c'; do
  check "left to the rules: $c" "$(pre "$c")" '.decision == "ask"'
done
# A guard that crashes must not let an allow rule run the command unchecked.
crash=$(mktemp -d)
cp "${CODEX_SETTINGS_HOOKS:-$HOME/Projects/codex-settings/hooks}/lib.sh" "$crash/"
for g in enforce-modern-cli block-git-destructive block-env-dump gh-json; do echo 'exit 1' > "$crash/$g.sh"; done
check "a crashed guard forces a prompt" "$(CODEX_SETTINGS_HOOKS=$crash pre 'git status')" '.decision == "force_ask"'
trash "$crash" 2>/dev/null || true

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]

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
  check "find is rewritten to fd" "$(pre "find . -name '*.md'")" \
    '.decision == "allow" and (.overwrite.CommandLine | startswith("fd "))'
fi

dir=$(mktemp -d)
printf '{"a":1}' > "$dir/t.json"
out=$(jq -cn --arg f "$dir/t.json" '{toolCall: {name: "write_to_file", args: {TargetFile: $f}}}' | bash adapt.sh post)
check "post hook answers {}"         "$out" '. == {}'
[ "$(wc -l < "$dir/t.json")" -gt 1 ] && pass=$((pass + 1)) || { fail=$((fail + 1)); echo "FAIL: JSON file not formatted"; }
trash "$dir" 2>/dev/null || true

echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]

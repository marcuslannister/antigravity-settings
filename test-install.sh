#!/usr/bin/env bash
# Self-check for the settings.json step of install.sh. Needs jq. Prints "ok".
# It runs a copy of install.sh with a temporary HOME and a stub agy, so no real file changes.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/home" "$tmp/repo" "$tmp/bin"
cp "$here/install.sh" "$tmp/repo/"
printf '#!/bin/sh\nexit 0\n' > "$tmp/bin/agy"
chmod +x "$tmp/bin/agy"
settings=$tmp/repo/settings.json
run() { HOME=$tmp/home PATH=$tmp/bin:$PATH bash "$tmp/repo/install.sh" >/dev/null 2>&1; }
check() { jq -e "$1" "$settings" >/dev/null || { echo "FAIL: $2: $(cat "$settings")"; exit 1; }; }

run
check '.permissions.allow | any(startswith("command(regex:git -C .* ("))' "no file"
check '[.permissions.allow[] | select(startswith("command(regex:git "))] | length == 2
  and all(test("[(|](reset|restore|clean|rebase|checkout|switch|branch|stash|tag|rm|config|remote|worktree)[|)]") | not)' \
  "a risky git subcommand is allowed"
check '[.permissions.allow[] | select(startswith("command(regex:gh "))] | length > 0
  and all(test("[(| ](api|auth|secret|delete|merge|checkout)[|)]") | not)' "a risky gh subcommand is allowed"
if [ -d /run/current-system ]; then
  check '.permissions.allow | index("read_file(/nix)") and index("read_file(/run/current-system)")' "Nix paths"
fi

echo '{"trustedWorkspaces":["/w"],"permissions":{"allow":["command(echo)","command(regex:gh run (rerun|cancel))"],"deny":["command(sudo)"]}}' > "$settings"
run
check '.trustedWorkspaces == ["/w"] and .permissions.deny == ["command(sudo)"]
  and .permissions.allow[0:2] == ["command(echo)", "command(regex:gh run (rerun|cancel))"]
  and (.permissions.allow | length > 2 and length == (unique | length))' "other keys and rules stay, no duplicate"

cp "$settings" "$tmp/before"
run
cmp -s "$settings" "$tmp/before" || { echo "FAIL: a second run changed the file"; exit 1; }

for bad in 'not json' '   '; do
  echo "$bad" > "$settings"
  if run; then echo "FAIL: bad JSON passed: '$bad'"; exit 1; fi
  [ "$(cat "$settings")" = "$bad" ] || { echo "FAIL: bad JSON was overwritten: '$bad'"; exit 1; }
done

# Restore valid settings.json and verify ponytail helper skills become manual-only.
echo '{}' > "$settings"
for s in ponytail-gain ponytail-help ponytail-debt ponytail-audit; do
  mkdir -p "$tmp/home/.gemini/config/plugins/ponytail/skills/$s"
  printf -- '---\nname: %s\ndescription: fixture\n---\nbody\n' "$s" \
    > "$tmp/home/.gemini/config/plugins/ponytail/skills/$s/SKILL.md"
done
run
for s in ponytail-gain ponytail-help ponytail-debt ponytail-audit; do
  grep -Fxq 'disable-model-invocation: true' "$tmp/home/.gemini/config/plugins/ponytail/skills/$s/SKILL.md" \
    || { echo "FAIL: $s was not patched"; exit 1; }
done
cp "$tmp/home/.gemini/config/plugins/ponytail/skills/ponytail-gain/SKILL.md" "$tmp/pt-once"
run
cmp -s "$tmp/home/.gemini/config/plugins/ponytail/skills/ponytail-gain/SKILL.md" "$tmp/pt-once" \
  || { echo "FAIL: second run changed patched ponytail skill"; exit 1; }
echo ok

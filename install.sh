#!/usr/bin/env bash
# Applies this repository to Antigravity CLI (agy). Safe to run again; update-local.sh runs it.
#   1. links ~/.gemini/antigravity-cli to this repository (the way ~/.codex links to codex-settings)
#   2. registers ~/.agents/skills and Anvil MCP servers in ~/.gemini/config, and drops retired local plugins/
#   3. adds allow and deny permission rules to settings.json
#   4. installs or refreshes third-party plugins and marks ponytail helper skills manual-only
set -uo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
link=$HOME/.gemini/antigravity-cli
config=$HOME/.gemini/config
# name -> source. `agy plugin install` of an installed plugin replaces it, so this also updates.
plugins=(
  "ponytail https://github.com/DietrichGebert/ponytail"
  "nowledge-mem https://github.com/nowledge-co/nowledge-mem-google-antigravity"
)

info() { printf '\033[0;32m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[0;31m!!!\033[0m %s\n' "$*" >&2; }
die() { warn "$*"; exit 1; }

command -v jq >/dev/null 2>&1 || die "jq is required"
if ! command -v agy >/dev/null 2>&1; then
  info "agy not found; nothing to apply"
  exit 0
fi

# 1. The link. A real directory holds agy's own state: move it into the repository first.
# .gitignore keeps that state out of Git.
target=$repo
case $repo in "$HOME"/*) target=../${repo#"$HOME"/} ;; esac
if [ -L "$link" ]; then
  [ "$(cd "$link" && pwd -P)" = "$repo" ] || die "$link points to another place; fix it by hand"
elif [ -d "$link" ]; then
  pgrep -x agy >/dev/null && die "agy is running; quit it, then run this script again"
  shopt -s dotglob nullglob
  for entry in "$link"/*; do
    [ -e "$repo/${entry##*/}" ] && die "$repo/${entry##*/} exists; move it away first"
  done
  for entry in "$link"/*; do mv -n "$entry" "$repo/" || die "could not move $entry"; done
  shopt -u dotglob nullglob
  rmdir "$link" || die "$link is not empty after the move"
  ln -s "$target" "$link" || die "cannot link $link; the state of agy is now in $repo"
  info "linked $link -> $target"
else
  mkdir -p "$(dirname "$link")"
  ln -s "$target" "$link" || die "cannot link $link"
  info "linked $link -> $target"
fi

# 2. agy reads customizations from ~/.gemini/config, not from the CLI directory.
mkdir -p "$config"
# agy logs "must be an absolute path" for a ~/ entry, so these are absolute.
edit_json() { # file, test, edit, jq args: apply the edit when the test is not true yet
  local file=$1 has=$2 edit=$3 tmp
  shift 3
  [ -s "$file" ] || echo '{}' > "$file"
  jq -e "$@" "$has" "$file" >/dev/null 2>&1 && return 0
  # Write a temp file beside the file, then rename it: an interrupted run leaves the old file whole.
  tmp=$(mktemp "$file.XXXXXX") || die "cannot create a temp file beside $file"
  # jq exits 0 with no output for a whitespace-only file: check the temp file before the rename.
  { cp -p "$file" "$tmp" && jq "$@" "$edit" "$file" > "$tmp" \
    && jq -e "$@" "$has" "$tmp" >/dev/null \
    && mv -f "$tmp" "$file"; } || { rm -f "$tmp"; die "cannot update $file"; }
}
# shellcheck disable=SC2016 # $p is a jq variable
register() { # file, path: add one path entry when it is not there
  edit_json "$config/$1" 'any(.entries[]?; .path == $p)' '.entries = ((.entries // []) + [{path: $p}])' --arg p "$2"
}
register skills.json "$HOME/.agents/skills"
if [ -f "$config/plugins.json" ]; then
  # shellcheck disable=SC2016
  edit_json "$config/plugins.json" 'any(.entries[]?; .path == $p1 or .path == $p2) | not' \
    '.entries = ((.entries // []) | map(select(.path != $p1 and .path != $p2)))' \
    --arg p1 "$link/plugins" --arg p2 "$repo/plugins"
fi
anvil_bridge=${ANVIL_BRIDGE:-$HOME/.emacs.d/anvil-stdio.sh}
if [ -f "$anvil_bridge" ]; then
  anvil_srv=$(jq -cn --arg c "$anvil_bridge" '{command: $c, args: ["--server-id=anvil", "--init-function=anvil-enable", "--stop-function=anvil-disable"]}')
  eval_srv=$(jq -cn --arg c "$anvil_bridge" '{command: $c, args: ["--server-id=emacs-eval"]}')
  # shellcheck disable=SC2016
  edit_json "$config/mcp_config.json" \
    '(.mcpServers.anvil == $a) and (.mcpServers["anvil-emacs-eval"] == $e) and ((.mcpServers // {}) | has("emacs-eval") | not)' \
    '.mcpServers = ((.mcpServers // {}) | del(.["emacs-eval"]) | .anvil = $a | .["anvil-emacs-eval"] = $e)' \
    --argjson a "$anvil_srv" --argjson e "$eval_srv"
fi
info "registered skills and MCP servers in $config"

# 3. Permission rules. This step only adds rules. settings.json stays untracked: it also holds the
# trusted folders of this machine.
# An allow rule runs a command with no prompt, outside the sandbox too. A regex rule matches one word
# for each token, so git needs a second form for `git -C <dir>`. Destructive git and rm prefixes go in
# permissions.deny so allow rules cannot run them silently.
git_cmds='(status|diff|log|show|add|commit|push|pull|fetch|merge|cherry-pick|revert|clone|mv|rev-parse|rev-list|merge-base|ls-files|ls-remote|show-ref|for-each-ref|cat-file|describe|shortlog|blame|grep)'
rules=(
  "command(regex:git $git_cmds)"
  "command(regex:git -C .* $git_cmds)"
  'command(regex:gh (pr|issue|run|release|repo|workflow|label|cache) (view|list|status|checks|diff|watch))'
  'command(regex:gh search (prs|issues|repos|code|commits))'
  'command(regex:gh pr (create|comment|edit|ready))'
  'command(regex:gh issue (create|comment|edit|close|reopen))'
  'command(regex:gh run (rerun|cancel))'
)
deny_rules=(
  'command(rm -rf)'
  'command(rm -fr)'
  'command(git restore)'
  'command(git reset --hard)'
  'command(git clean -fd)'
  'command(git clean -f)'
  'command(git checkout --)'
  'command(git checkout -f)'
  'command(git commit --amend)'
  'command(git commit --no-verify)'
  'command(git commit -n)'
  'command(git push --force)'
  'command(git push -f)'
  'command(git push --force-with-lease)'
)
# The agy sandbox hides /nix and /run, so a Nix shell cannot start in it.
[ -d /run/current-system ] && rules+=('read_file(/run/current-system)' 'read_file(/nix)')
# shellcheck disable=SC2016 # $r, $d, and $ARGS are jq variables
edit_json "$link/settings.json" \
  '(($r - (.permissions.allow // [])) == []) and (($d - (.permissions.deny // [])) == [])' \
  '.permissions.allow = ((.permissions.allow // []) + ($r - (.permissions.allow // [])))
   | .permissions.deny = ((.permissions.deny // []) + ($d - (.permissions.deny // [])))' \
  --argjson r "$(jq -cn '$ARGS.positional' --args "${rules[@]}")" \
  --argjson d "$(jq -cn '$ARGS.positional' --args "${deny_rules[@]}")"
info "added the permission rules to settings.json"

# 4. Third-party plugins. A failure is a warning: the next run tries again.
status=0
for item in "${plugins[@]}"; do
  read -r name url <<<"$item"
  if agy plugin install "$url" >/dev/null 2>&1; then info "plugin $name installed from $url"
  else warn "plugin $name: agy plugin install $url failed"; status=1; fi
done

# 5. Make ponytail helper skills manual-only (matching claude-code-settings hooks/ponytail-lean.sh).
# `agy plugin install` above replaces the plugin folder, so reapply on every run.
ponytail_skills="$config/plugins/ponytail/skills"
if [ -d "$ponytail_skills" ]; then
  pt_changed=0
  for skill in ponytail-gain ponytail-help ponytail-debt ponytail-audit; do
    file="$ponytail_skills/$skill/SKILL.md"
    [ -f "$file" ] || continue
    tmp=$(mktemp "$file.XXXXXX") || { warn "ponytail-lean: cannot create temp file for $file"; status=1; continue; }
    cp -p "$file" "$tmp"
    rc=0
    awk -v n="name: $skill" '
      { l[NR] = $0 }
      NR == 1 && $0 != "---" { bad = 1 }
      NR > 1 && !end && $0 == "---" { end = NR }
      !end && $0 == n { name = NR }
      !end && $0 == "disable-model-invocation: true" { flag = 1 }
      END {
        if (bad || !end || !name) exit 2
        if (flag) exit 3
        for (i = 1; i <= NR; i++) { print l[i]; if (i == name) print "disable-model-invocation: true" }
      }
    ' "$file" > "$tmp" || rc=$?
    case "$rc" in
      0) mv -f "$tmp" "$file"; pt_changed=1 ;;
      3) rm -f "$tmp" ;;
      *) rm -f "$tmp"; warn "ponytail-lean: anchor not found in $file; patch skipped"; status=1 ;;
    esac
  done
  [ "$pt_changed" -eq 1 ] && info "made ponytail helper skills manual-only"
fi
exit $status

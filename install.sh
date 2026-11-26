#!/usr/bin/env bash
# Applies this repository to Antigravity CLI (agy). Safe to run again; update-local.sh runs it.
#   1. links ~/.gemini/antigravity-cli to this repository (the way ~/.codex links to codex-settings)
#   2. registers plugins/ and ~/.agents/skills in ~/.gemini/config, where agy reads them
#   3. installs or refreshes the third-party plugins (a reinstall replaces the plugin folder)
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
register() { # file, path: add one path entry when it is not there
  local file=$config/$1 tmp
  [ -s "$file" ] || echo '{}' > "$file"
  jq -e --arg p "$2" 'any(.entries[]?; .path == $p)' "$file" >/dev/null 2>&1 && return 0
  # Write a temp file beside the registry, then rename it: an interrupted run leaves the old file whole.
  tmp=$(mktemp "$file.XXXXXX") || die "cannot create a temp file beside $file"
  # jq exits 0 with no output for a whitespace-only file: check that the entry is in the temp file before the rename.
  { cp -p "$file" "$tmp" && jq --arg p "$2" '.entries = ((.entries // []) + [{path: $p}])' "$file" > "$tmp" \
    && jq -e --arg p "$2" 'any(.entries[]?; .path == $p)' "$tmp" >/dev/null \
    && mv -f "$tmp" "$file"; } || { rm -f "$tmp"; die "cannot update $file"; }
}
register plugins.json "$link/plugins"
register skills.json "$HOME/.agents/skills"
info "registered plugins and skills in $config"

# 3. Third-party plugins. A failure is a warning: the next run tries again.
status=0
for item in "${plugins[@]}"; do
  read -r name url <<<"$item"
  if agy plugin install "$url" >/dev/null 2>&1; then info "plugin $name installed from $url"
  else warn "plugin $name: agy plugin install $url failed"; status=1; fi
done
exit $status

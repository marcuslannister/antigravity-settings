# Antigravity CLI Settings

Skills, plugins, Anvil MCP wiring, and static permission rules for [Antigravity CLI](https://antigravity.google/) (`agy`).

This repository is `~/.gemini/antigravity-cli`: `install.sh` links that path here, as `~/.codex` links to `codex-settings`. `.gitignore` tracks only the repository files; agy's own state (conversations, history, logs) stays untracked.

## Install

Run `./install.sh` after cloning or pulling. `agent-tooling/update-local.sh` in `agent-scripts` runs it too. Quit agy before the first run: it moves an existing `~/.gemini/antigravity-cli` directory into this repository.

`install.sh` does five things:

- Links `~/.gemini/antigravity-cli` to this repository.
- Registers `~/.agents/skills` in `~/.gemini/config/skills.json`, and removes any retired `~/.gemini/antigravity-cli/plugins` entry from `~/.gemini/config/plugins.json`.
- Registers the `anvil` and `anvil-emacs-eval` stdio MCP servers (`$HOME/.emacs.d/anvil-stdio.sh`) in `~/.gemini/config/mcp_config.json` when that bridge script exists.
- Adds static `permissions.allow` and `permissions.deny` rules to `settings.json` (untracked per machine).
- Installs or refreshes the third-party `ponytail` and `nowledge-mem` plugins with `agy plugin install`, and marks the four `ponytail-*` helper skills manual-only.

Check the installer with `bash test-install.sh`.

## Permission rules

`install.sh` adds `permissions.allow` rules for routine `git` and `gh` operations (plus `/nix` and `/run/current-system` read access on Nix machines), and `permissions.deny` rules for destructive prefixes (`rm -rf`, `rm -fr`, `git restore`, `git reset --hard`, `git clean -f`/`-fd`, `git checkout --`/`-f`, `git commit --amend`/`--no-verify`/`-n`, and `git push --force`/`-f`/`--force-with-lease`). No PreToolUse Bash guard hooks run on every command.

## What is here

| Part | Where | Shared with other CLIs |
| --- | --- | --- |
| Skills | `~/.agents/skills` | Claude Code, Codex, Pi |
| Anvil MCP | `~/.gemini/config/mcp_config.json` (`anvil`, `anvil-emacs-eval`) | Claude Code, Codex, Pi |
| Plugins | `agy plugin install` | `ponytail`, `nowledge-mem` |
| Global instructions | `~/.gemini/config/AGENTS.md` -> `agent-scripts/global/AGENTS.codex.md` | `~/.codex/AGENTS.md`, `~/.pi/agent/AGENTS.md` |

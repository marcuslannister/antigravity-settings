# Antigravity CLI Settings

Hooks, skills, and plugins for [Antigravity CLI](https://antigravity.google/) (`agy`), the same ones as in `codex-settings`.

This repository is `~/.gemini/antigravity-cli`: `install.sh` links that path here, as `~/.codex` links to `codex-settings`. `.gitignore` tracks only the files below; agy's own state (conversations, history, logs) stays untracked.

## Install

Clone `codex-settings` first (the hooks run its scripts), then run `./install.sh` after cloning or pulling. `agent-tooling/update-local.sh` in `agent-scripts` runs it too. Quit agy before the first run: it moves the existing `~/.gemini/antigravity-cli` into this repository.

`install.sh` does three things:

- Links `~/.gemini/antigravity-cli` to this repository.
- Registers `plugins/` in `~/.gemini/config/plugins.json` and `~/.agents/skills` in `~/.gemini/config/skills.json`. agy reads customizations from `~/.gemini/config`, not from the CLI directory.
- Installs or refreshes the third-party plugins `ponytail` and `nowledge-mem` with `agy plugin install`.

## What is here

| Part | Where | Same as in codex-settings |
| --- | --- | --- |
| Hooks | `plugins/guards/` | `enforce-modern-cli`, `block-git-destructive`, `block-env-dump`, `gh-json` (before `run_command`), `format-json` (after a file write) |
| Skills | `~/.agents/skills` (shared root, no copy) | the skills that Codex reads |
| Plugins | `agy plugin install` | `ponytail`, `nowledge-mem` |
| Global instructions | `~/.gemini/config/AGENTS.md`, a link to `agent-scripts/global/AGENTS.codex.md` that `global/bin/setup-agent-instructions.sh` makes | `~/.codex/AGENTS.md` |

The `guards` plugin does not copy the hooks. `plugins/guards/hooks/adapt.sh` turns an agy payload into the Codex payload, runs the script in `~/Projects/codex-settings/hooks/`, and turns the answer back (`CODEX_SETTINGS_HOOKS` overrides the path). A missing script denies the command, so a lost clone does not switch the guards off without notice. A pass answers `ask`: the call goes through the normal permission flow.

The adapter never rewrites a command. When `enforce-modern-cli` has a modern form of the command (`find -name` to `fd`, `sed -i` to `sd`), the adapter denies the call and names that form in the reason. The agent then sends it as a new call, and all guards and the permission flow check it. After a failed file edit (the PostToolUse event has an `error`), `format-json` does not run.

Check the adapter with `bash plugins/guards/hooks/test-adapt.sh`.

## Not ported

- `redirect-to-anvil`: agy has no Anvil MCP server configured, so its redirect would name tools that do not exist.
- `context-handoff`: it reads Codex rollout `token_count` events; an agy transcript has no such events.
- `herdr-agent-state`: Herdr installs and owns that hook.
- The Nowledge Stop hook: the `nowledge-mem` plugin has its own.
- `visualize@openai-bundled` and `waza@waza`: OpenAI-only, and disabled.
- MCP servers.

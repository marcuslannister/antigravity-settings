# Antigravity CLI Settings

Hooks, skills, and plugins for [Antigravity CLI](https://antigravity.google/) (`agy`), the same ones as in `codex-settings`.

This repository is `~/.gemini/antigravity-cli`: `install.sh` links that path here, as `~/.codex` links to `codex-settings`. `.gitignore` tracks only the files below; agy's own state (conversations, history, logs) stays untracked.

## Install

Clone `codex-settings` first (the hooks run its scripts), then run `./install.sh` after cloning or pulling. `agent-tooling/update-local.sh` in `agent-scripts` runs it too. Quit agy before the first run: it moves the existing `~/.gemini/antigravity-cli` into this repository.

`install.sh` does four things:

- Links `~/.gemini/antigravity-cli` to this repository.
- Registers `plugins/` in `~/.gemini/config/plugins.json` and `~/.agents/skills` in `~/.gemini/config/skills.json`. agy reads customizations from `~/.gemini/config`, not from the CLI directory.
- Adds [permission rules](#permission-rules) to `settings.json`. `settings.json` stays untracked, because it holds the trusted folders and permission answers of each machine.
- Installs or refreshes the third-party plugins `ponytail` and `nowledge-mem` with `agy plugin install`.

Check the settings step with `bash test-install.sh`.

## Permission rules

An allow rule runs a command with no prompt, outside the sandbox too. A command with no rule still runs in the sandbox; outside it, the `auto` mode of agy decides whether to ask. `install.sh` only adds rules. To drop one, remove it from `install.sh` and from `settings.json`.

| Runs with no prompt | No allow rule (examples) |
| --- | --- |
| `git` and `git -C <dir>`: `status`, `diff`, `log`, `show`, `add`, `commit`, `push`, `pull`, `fetch`, `merge`, `cherry-pick`, `revert`, `clone`, `mv`, and read-only plumbing, `blame`, `grep` | `branch`, `tag`, `stash`, `checkout`, `switch`, `reset`, `rm`, `config`, `remote` |
| `gh` reads (`view`, `list`, `status`, `checks`, `diff`, `watch`) and `gh search` | `gh api`, `gh auth`, `gh secret`, `gh <group> delete` |
| `gh pr create/comment/edit/ready`, `gh issue create/comment/edit/close/reopen`, `gh run rerun/cancel` | `gh pr merge`, `gh pr close`, `gh pr checkout`, `gh release create`, `gh repo create/edit` |

The `guards` plugin still denies a force push, a push that removes remote refs (`--delete`, `-d`, `--mirror`, `--prune`, `:<ref>`), `commit --amend`, and the other cases in `block-git-destructive.sh` of `codex-settings`.

An allow rule matches the first words only. Thus the `guards` adapter forces a prompt for a `git` or `gh` option that runs a program, writes or sends a file, or deletes a comment (for example `grep -O`, `--output`, `--upload-pack`, `--body-file`, `--delete-last`), and when a guard crashes.

These rules and guards stop mistakes. They are not a security boundary: `git commit` runs the hooks of the repository, outside the sandbox, `git diff` can print a file outside the repository, and quoting tricks or Git config can pass the checks.

On a Nix machine, `install.sh` also adds `read_file(/run/current-system)` and `read_file(/nix)`. The agy sandbox hides these paths, so a Nix shell cannot start in it.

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

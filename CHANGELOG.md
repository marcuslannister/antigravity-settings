# Changelog

## Unreleased

- Retire `plugins/guards/`, clear `~/.gemini/antigravity-cli/plugins` from `~/.gemini/config/plugins.json`, register the `anvil` and `anvil-emacs-eval` stdio MCP servers (`$HOME/.emacs.d/anvil-stdio.sh`) in `~/.gemini/config/mcp_config.json`, and add static destructive `rm` and `git` `permissions.deny` rules in `install.sh` (covered by `test-install.sh`).
- `install.sh` makes the four `ponytail` helper skills (`ponytail-gain`, `ponytail-help`, `ponytail-debt`, `ponytail-audit`) manual-only (`disable-model-invocation: true`) after `agy plugin install`, matching `claude-code-settings` `hooks/ponytail-lean.sh`. Covered by `test-install.sh`.
- `install.sh` adds allow rules for most `git` and `gh` commands to `settings.json`, so agy runs them with no prompt, `git push` included. The README lists the rules. The `guards` plugin still denies a force push and, with the current `codex-settings`, a push that removes remote refs. The `guards` adapter now forces a prompt for options that run a program, write or send a file, or delete a comment, and when a guard crashes, because an allow rule also allows every option. The rules are not a security boundary.
- Fix: on a Nix machine, `install.sh` adds the `read_file(/run/current-system)` and `read_file(/nix)` rules to `settings.json`. Before, no sandboxed command could start, because the agy sandbox hid the Nix shell, so each command needed a second run outside the sandbox. `test-install.sh` checks the step.
- Global instructions: `~/.gemini/config/AGENTS.md` links to `agent-scripts/global/AGENTS.codex.md`. `global/bin/setup-agent-instructions.sh` in agent-scripts makes the link. Before, agy had no global rules.
- Add the repository, linked as `~/.gemini/antigravity-cli` by `install.sh`. It has the `guards` plugin (the codex-settings safety hooks, run through `hooks/adapt.sh`), registers the shared `~/.agents/skills` root, and installs the `ponytail` and `nowledge-mem` plugins.
- Change: the `guards` adapter denies a call that `enforce-modern-cli` would rewrite (`find` to `fd`, `sed -i` to `sd`) and names the new command in the reason. Before, it answered `allow` with an `overwrite`, which skipped the user's prompt, and the later guards never checked the new command.
- Fix: `format-json` does not run after a failed file edit (the PostToolUse event has an `error`).
- Fix: `install.sh` writes each registry in `~/.gemini/config` to a temp file and renames it, and does not touch a registry that already has the entry.
- Fix: `install.sh` does not replace a registry with an empty file. A whitespace-only registry now stops the script with an error and keeps its bytes.
- Fix: `install.sh` stops when it cannot make the `~/.gemini/antigravity-cli` link.
- Not yet run in a logged-in agy: the tool and argument names come from the Antigravity hook docs and the Nowledge plugin, and `ask` as the pass answer is from the docs.

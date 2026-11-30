# Changelog

## Unreleased

- Global instructions: `~/.gemini/config/AGENTS.md` links to `agent-scripts/global/AGENTS.codex.md`. `global/bin/setup-agent-instructions.sh` in agent-scripts makes the link. Before, agy had no global rules.
- Add the repository, linked as `~/.gemini/antigravity-cli` by `install.sh`. It has the `guards` plugin (the codex-settings safety hooks, run through `hooks/adapt.sh`), registers the shared `~/.agents/skills` root, and installs the `ponytail` and `nowledge-mem` plugins.
- Change: the `guards` adapter denies a call that `enforce-modern-cli` would rewrite (`find` to `fd`, `sed -i` to `sd`) and names the new command in the reason. Before, it answered `allow` with an `overwrite`, which skipped the user's prompt, and the later guards never checked the new command.
- Fix: `format-json` does not run after a failed file edit (the PostToolUse event has an `error`).
- Fix: `install.sh` writes each registry in `~/.gemini/config` to a temp file and renames it, and does not touch a registry that already has the entry.
- Fix: `install.sh` does not replace a registry with an empty file. A whitespace-only registry now stops the script with an error and keeps its bytes.
- Fix: `install.sh` stops when it cannot make the `~/.gemini/antigravity-cli` link.
- Not yet run in a logged-in agy: the tool and argument names come from the Antigravity hook docs and the Nowledge plugin, and `ask` as the pass answer is from the docs.

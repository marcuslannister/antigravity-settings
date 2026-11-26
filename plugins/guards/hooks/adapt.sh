#!/usr/bin/env bash
# Runs the codex-settings hooks on Antigravity hook payloads. Usage: adapt.sh pre|post
# Antigravity sends {toolCall:{name,args}} and reads {decision,reason}.
# The codex-settings hooks read {tool_name,tool_input} and print hookSpecificOutput.
# Tool and argument names (run_command/CommandLine, TargetFile) come from the
# Antigravity hook docs and the Nowledge plugin; not yet run in a logged-in agy.
set -uo pipefail

hooks=${CODEX_SETTINGS_HOOKS:-$HOME/Projects/codex-settings/hooks}
input=$(cat)

case ${1:-} in
  pre)
    command=$(jq -r '.toolCall.args.CommandLine // empty' <<<"$input")
    # `ask` leaves the call to the normal permission flow; `allow` would skip the user's prompt.
    [ -n "$command" ] || { echo '{"decision":"ask"}'; exit 0; }
    payload=$(jq -cn --arg c "$command" '{tool_name: "Bash", tool_input: {command: $c}}')
    for guard in enforce-modern-cli block-git-destructive block-env-dump gh-json; do
      # A guard that cannot run must not pass silently: deny, so the missing clone shows at once.
      if [ ! -f "$hooks/$guard.sh" ]; then
        jq -cn --arg r "Blocked: $hooks/$guard.sh is missing. Clone codex-settings (see the README) or set CODEX_SETTINGS_HOOKS." \
          '{decision: "deny", reason: $r}'
        exit 0
      fi
      # A guard that crashes fails open, as it does in Codex.
      out=$(bash "$hooks/$guard.sh" <<<"$payload" 2>/dev/null) || continue
      [ -n "$out" ] || continue
      case $(jq -r '.hookSpecificOutput.permissionDecision // empty' <<<"$out") in
        deny)
          jq -c '{decision: "deny", reason: .hookSpecificOutput.permissionDecisionReason}' <<<"$out"
          exit 0 ;;
        allow)
          # A rewrite (find -> fd) is not applied: `allow` would skip the user's prompt, and the
          # new command would skip the later guards. Deny and name it: the agent sends it as a new call.
          new=$(jq -r '.hookSpecificOutput.updatedInput.command // empty' <<<"$out")
          if [ -n "$new" ]; then
            jq -cn --arg c "$new" '{decision: "deny", reason: ("Blocked. Run this command instead, in a new call: " + $c)}'
            exit 0
          fi ;;
      esac
    done
    echo '{"decision":"ask"}' ;;
  post)
    file=$(jq -r '.toolCall.args.TargetFile // empty' <<<"$input")
    # A failed edit leaves the file as it was: do not format it.
    error=$(jq -r '.error // empty' <<<"$input")
    if [ -z "$error" ] && [ -n "$file" ] && [ -f "$hooks/format-json.sh" ]; then
      jq -cn --arg f "$file" '{tool_name: "Write", tool_input: {file_path: $f}}' \
        | bash "$hooks/format-json.sh" >/dev/null 2>&1
    fi
    echo '{}' ;;
  *) echo '{}' ;;
esac
exit 0

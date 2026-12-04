#!/usr/bin/env bash
# Runs the codex-settings hooks on Antigravity hook payloads. Usage: adapt.sh pre|post
# Antigravity sends {toolCall:{name,args}} and reads {decision,reason}.
# The codex-settings hooks read {tool_name,tool_input} and print hookSpecificOutput.
# Tool and argument names (run_command/CommandLine, TargetFile) come from the
# Antigravity hook docs and the Nowledge plugin; not yet run in a logged-in agy.
set -uo pipefail

hooks=${CODEX_SETTINGS_HOOKS:-$HOME/Projects/codex-settings/hooks}
input=$(cat)

# An allow rule of agy matches the first words of a command, so it also allows every option after
# them. Success only when no git or gh command carries an option that runs a program, writes or sends
# a file, or deletes a comment. A failure here, also a crash, forces a prompt.
safe_options() (
  # shellcheck source=/dev/null
  source "$hooks/lib.sh" || exit 1
  # Join continued lines: read_command cuts a command at each new line.
  read_command "$(jq -c '.tool_input.command |= gsub("\\\\\n"; " ")' <<<"$1")"
  for seg in ${SEGMENTS[@]+"${SEGMENTS[@]}"}; do
    read -ra words <<<"$seg"
    re=
    case ${words[0]-} in
      gh) re='-[A-Za-z]*[FT].*|--(body-f|delete-l|templ|recov).*' ;;
      git)
        [[ $seg =~ \ -c\ [A-Za-z]+\. ]] && exit 1 # git -c section.name=value
        # git accepts any unique start of a long option, so each pattern is a shortest one.
        # Each subcommand name in the command adds its options, so a -C path cannot hide one.
        re='|--ou.*' # --output: diff, log, show, rev-list, shortlog, and blame all write the file
        for word in "${words[@]}"; do
          case $word in
            clone) re+='|-[A-Za-z0-9]*[uc].*|--(co|te|u).*' ;;
            push) re+='|--(rece|e).*' ;;
            fetch | pull) re+='|--upl.*' ;;
            ls-remote) re+='|--(u|exe).*' ;;
            grep) re+='|-[A-Za-z0-9]*O.*|--op.*' ;;
            diff | log | show) re+='|--(ext|no-i).*' ;;
          esac
        done
        re=${re#|} ;;
    esac
    [ -n "$re" ] || continue
    for word in "${words[@]}"; do
      [[ $word =~ ^($re)$ ]] && exit 1
    done
  done
  exit 0
)

case ${1:-} in
  pre)
    command=$(jq -r '.toolCall.args.CommandLine // empty' <<<"$input")
    # `ask` leaves the call to the normal permission flow; `allow` would skip the user's prompt.
    # `force_ask` prompts even when an allow rule matches.
    [ -n "$command" ] || { echo '{"decision":"ask"}'; exit 0; }
    payload=$(jq -cn --arg c "$command" '{tool_name: "Bash", tool_input: {command: $c}}')
    decision=ask
    for guard in enforce-modern-cli block-git-destructive block-env-dump gh-json; do
      # A guard that cannot run must not pass silently: deny, so the missing clone shows at once.
      if [ ! -f "$hooks/$guard.sh" ]; then
        jq -cn --arg r "Blocked: $hooks/$guard.sh is missing. Clone codex-settings (see the README) or set CODEX_SETTINGS_HOOKS." \
          '{decision: "deny", reason: $r}'
        exit 0
      fi
      # A guard that crashes does not deny, but an allow rule must not run the command unchecked.
      out=$(bash "$hooks/$guard.sh" <<<"$payload" 2>/dev/null) || { decision=force_ask; continue; }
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
    safe_options "$payload" >/dev/null 2>&1 || decision=force_ask
    printf '{"decision":"%s"}\n' "$decision" ;;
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

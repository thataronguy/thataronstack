#!/usr/bin/env bash
# PreToolUse (Edit|Write|MultiEdit|NotebookEdit): block file edits while the verify phase runs.
# Verify must observe, not fix. Only .claude/evidence/ is writable.
in=$(cat)
case "$(printf '%s' "$in" | jq -r '.agent_type // empty')" in
  thataronstack:verifier|verifier) ;;
  *) exit 0 ;;
esac
f=$(printf '%s' "$in" | jq -r '.tool_input.file_path // .tool_input.notebook_path // empty')
case "$f" in */.claude/evidence/*|.claude/evidence/*) exit 0 ;; esac
echo "BLOCKED: verify phase is read-only. Report the problem as FAIL with evidence; build fixes it." >&2
exit 2

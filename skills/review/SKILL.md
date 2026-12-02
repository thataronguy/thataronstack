---
name: review
description: Review phase - correctness-only review of the branch diff; flags auth/data changes for security review. Called by feature and fix.
context: fork
agent: thataronstack:reviewer
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/diff.sh" *)
---

Review this diff for correctness bugs only. Context from the caller: $ARGUMENTS

!`"${CLAUDE_PLUGIN_ROOT}/scripts/diff.sh"`

Return only your FINDINGS / SECURITY block.

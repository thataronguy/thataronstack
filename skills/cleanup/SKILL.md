---
name: cleanup
description: Cleanup phase - remove merged clean worktrees and branches, stale build folders, unavailable simulators; report GB freed. Also runs automatically on session start when disk is low.
context: fork
model: haiku
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/cleanup.sh")
---

Cleanup report:

!`"${CLAUDE_PLUGIN_ROOT}/scripts/cleanup.sh"`

Return the report above verbatim. Do not run anything else and do not delete anything yourself.

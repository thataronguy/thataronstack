---
name: verify
description: Verify phase - run the real app/CLI against acceptance checks and existing flows, return evidence. Called by feature and fix.
context: fork
agent: thataronstack:verifier
argument-hint: <task and acceptance checks>
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/diff.sh" *)
---

Verify this change by running it.

Task and acceptance checks:
$ARGUMENTS

Branch and changed files:
!`"${CLAUDE_PLUGIN_ROOT}/scripts/diff.sh" --stat`

If a feature flag is named, verify each check with the flag ON, and verify that existing flows behave as before with it OFF.
Save screenshots to `.claude/evidence/` (gitignored). Return only your VERDICT block.

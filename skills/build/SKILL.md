---
name: build
description: Build phase - write a failing test, then implement, in the current worktree. Called by the feature and fix skills.
context: fork
argument-hint: mode=<feature|fix|fix-verify|fix-review> <task, checks, flag, notes>
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/check.sh") Bash("${CLAUDE_PLUGIN_ROOT}/scripts/diff.sh" *)
---

# Build

Input: $ARGUMENTS

## Guard
!`"${CLAUDE_PLUGIN_ROOT}/scripts/diff.sh" --stat`

If the branch above is `main`/`master`, or the dir isn't under `.claude/worktrees/`, stop and return `BLOCKED: not in a feature worktree`.

## Steps
1. Read CLAUDE.md and only the files you need.
2. **Test first.**
   - `mode=fix`: write a test that reproduces the bug. Run it and confirm it fails for the reported reason. If you can't reproduce it, return `NOT REPRODUCED` with what you tried, and stop.
   - `mode=feature`: write test(s) covering the acceptance checks. Run them and confirm they fail.
   - Pure UI tweaks (copy, spacing, color) may use a screenshot check instead. Note the route and state to capture.
   - `fix-verify` / `fix-review`: add or adjust a test that catches each reported problem, then fix it.
3. **Implement** the smallest change that passes. Follow existing patterns.
   - Flag given: gate all new user-facing behavior behind it (default off). Old behavior stays unchanged when it's off.
   - DB: expand-only (add tables/nullable columns, backfill, dual-read/write). No drops, renames or new NOT NULLs on existing columns.
4. **Check**: run `"${CLAUDE_PLUGIN_ROOT}/scripts/check.sh" </dev/null`. It prints only failures (last 100 lines). Fix and re-run until it exits 0, at most 3 rounds.
5. Commit locally with a clear message (`feat:`/`fix:` …). Don't push.

Formatting runs automatically on every edit; don't run formatters yourself.

## Return (≤12 lines, nothing else)
```
BUILD: DONE | NOT REPRODUCED | BLOCKED | CHECKS FAILING
tests: <files added/changed> (failed first: yes/no)
changed: <files>
flag: <name or none>  db: <none | expand-only: what>
notes: <anything verify/review must know>
```

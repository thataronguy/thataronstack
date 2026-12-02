---
name: fix
description: Fix a bug end to end - reproduce with a failing test, fix, verify, review, PR, then (after the owner merges) deploy and cleanup.
argument-hint: <bug description, issue link, or error>
disable-model-invocation: true
---

# Fix: $ARGUMENTS

Same loop as the `feature` skill, with these differences. Read `${CLAUDE_PLUGIN_ROOT}/skills/feature/SKILL.md` once and follow it, applying the changes below.

Hard rules: never push to main, never merge (the owner merges), never force a deploy.

## Differences from feature

**Plan (step 0)**
- If given an issue link, read it with `gh issue view`. Pull out: expected vs actual behavior, steps, environment.
- Spec first, as in feature: if a spec from the owner's plan phase exists, take the acceptance checks from it. Only if there's none, write quick ones: "the reproduction no longer fails" + "<expected behavior> happens" + one check that the nearest existing flow still works.
- **Flag only if the fix is risky**: it changes a shared code path, data writes, auth, billing, or behavior users rely on. Otherwise no flag.
- Worktree name: `fix-<slug>`.

**Build (step 2)**
Invoke `thataronstack:build` with `mode=fix`. Its first step must be a failing test that reproduces the bug, run and confirmed failing **for the reported reason** before any fix is written. If it can't reproduce, build stops and returns `NOT REPRODUCED` with what it tried. Then stop and ask the owner for more detail. Don't guess-fix.

**PR (step 5)**
The PR summary includes: root cause (1–2 lines), the reproducing test, and why the fix is safe.

Everything else (verify, review, security-review, preview, pause for merge, deploy, cleanup) is identical to feature.

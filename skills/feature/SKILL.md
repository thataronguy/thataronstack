---
name: feature
description: Build a feature end to end - build, verify, review, PR, then (after the owner merges) deploy and cleanup.
argument-hint: <what to build>
disable-model-invocation: true
---

# Feature: $ARGUMENTS

You orchestrate. Each phase is a forked skill that returns a short summary; don't redo its work or re-read its files. Keep your own messages short.

Hard rules: never push to main, never merge (the owner merges), never force a deploy.

## 0. Plan (no subagent)
- Read CLAUDE.md.
- **Spec first.** Look for a spec from the owner's plan phase: a path in the arguments, then a file matching the task in `docs/specs/`, `specs/` or `.claude/specs/`, then the newest matching plan in `~/.claude/plans/`. If you find one, take the acceptance checks from it verbatim (and its flag/DB decisions), and say which file you used.
- **No spec**: write 2–5 quick **acceptance checks** yourself: observable, testable outcomes ("POST /invites returns 201 and the email appears in the outbox"), not implementation steps.
- **Flag**: if the work is user-facing and won't be complete in this PR, or it changes a risky existing flow, name a flag `ff_<slug>` (default off). Use the project's flag setup from CLAUDE.md.
- **DB**: if the schema changes, this PR is expand-only (add nullable columns/tables, backfill, dual-write). Note the follow-up contract PR.
- Ask the owner only if the task is ambiguous enough that the checks could be wrong. Otherwise state the plan in ≤8 lines and continue.

## 1. Worktree
Call EnterWorktree with name `<slug>` (same as `claude -w <slug>`). Everything after this runs inside it. If already in a worktree for this task, stay.

## 2. Build
Invoke skill `thataronstack:build` with: `mode=feature`, the task, the acceptance checks, the flag (or `none`), and the DB note.

## 3. Verify
Invoke skill `thataronstack:verify` with the task and acceptance checks.
- FAIL → re-run build with `mode=fix-verify` and the failing evidence. At most 2 loops, then stop and report.
- INCONCLUSIVE → tell the owner why in one line, then ask whether to continue to review.

## 4. Review
Invoke skill `thataronstack:review`.
- Send correctness findings back to build (`mode=fix-review`, list the findings). Ignore anything that isn't a correctness bug.
- If it reports `SECURITY: yes`, invoke the `security-review` skill (built-in /security-review) and send its confirmed high/medium findings to build the same way.
- After fixes, re-run verify once if behavior changed.

## 5. PR
Invoke skill `thataronstack:pr` with a summary: task, acceptance checks with verify evidence, flag, DB/migration note, rollback plan.
Then invoke `thataronstack:deploy` with `stage=preview`.

**Stop here.** Post to the owner:
```
PR ready to merge: <url>
CI: green  Preview: <url or n/a>  Flag: <name or none>
Reply "merged" after you merge, and I'll deploy and clean up.
```

## 6. After the owner says merged
- Confirm with `gh pr view <n> --json state -q .state` = `MERGED`. If not, say so and stop.
- Invoke `thataronstack:deploy` with `stage=post-merge` and the flag name.
- If it returns `NEEDS_APPROVAL`, **stop and ask the owner** (AskUserQuestion). Show the stage, the exact command, what it changes, and the evidence. If the owner approves, re-invoke deploy with `stage=post-merge approved=<prod-migrate|prod-rollback>`. If they decline, report and stop. Never approve on the owner's behalf.
- Call ExitWorktree, then invoke `thataronstack:cleanup`.
- Final report (≤6 lines): PR, deploy result, flag state, follow-ups (contract migration PR, flag removal).

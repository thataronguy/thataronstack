---
name: pr
description: PR phase - commit, push the feature branch, open the PR, and get CI green. Never merges. Called by feature and fix.
context: fork
argument-hint: <PR summary - task, evidence, flag, migration, rollback>
allowed-tools: Bash("${CLAUDE_PLUGIN_ROOT}/scripts/diff.sh" *)
---

# PR

Input: $ARGUMENTS

!`"${CLAUDE_PLUGIN_ROOT}/scripts/diff.sh" --stat`

Rules: never push to main/master, never merge, never `--force` (use `--force-with-lease` only on this branch if a rebase demands it). A hook runs gitleaks on every `git push` and blocks on findings. If it blocks, remove the secret from history, then retry. Never bypass it.

## Steps
1. If the branch above is main/master, stop and return `BLOCKED`.
2. Stage the intended changes only (no `.claude/evidence/`, `.env*`, build output). Commit with a conventional message.
3. `git push -u origin HEAD`.
4. Open the PR if none exists: `gh pr create --base <default branch> --title "<conventional title>" --body-file -`. Body sections: **What**, **Acceptance checks** (with verify evidence), **Flag**, **DB/Migrations** (expand-only; contract follow-up), **Rollback**, **Risk**.
5. Watch CI: `gh pr checks --watch --interval 30` (use a 10-minute Bash timeout; repeat while pending).
6. For each failing check:
   - Read only the failure: `gh run view <run-id> --log-failed | tail -n 100`.
   - **Flaky** (timeout, network, runner/infra error, or it passes locally on the same commit): `gh run rerun <run-id> --failed`, once per check. If it fails again, treat it as real.
   - **Real**: fix it, run `"${CLAUDE_PLUGIN_ROOT}/scripts/check.sh" </dev/null`, commit, push, watch again.
   - At most **3 fix rounds per check**. Then stop and report. Don't keep trying.
7. Done when all required checks are green and the PR is mergeable (`gh pr view --json mergeable,mergeStateStatus`).

## Return (≤8 lines)
```
PR: <url>  state: MERGE-READY | BLOCKED | CI FAILING
checks: <name: pass|fail (rounds used)>, ...
reruns: <check names rerun as flaky, or none>
blocker: <one line, if any>
```

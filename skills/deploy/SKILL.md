---
name: deploy
description: Deploy phase - check the PR preview, or after merge run expand migrations, staging, gradual/flagged prod, health check, rollback on failure. Called by feature and fix.
context: fork
agent: thataronstack:deploy-watcher
argument-hint: stage=<preview|post-merge> [flag=<name>] [pr=<number>] [approved=<prod-migrate|prod-rollback>]
---

Run the deploy phase: $ARGUMENTS

- `stage=preview`: run only stage PREVIEW for this PR.
- `stage=post-merge`: run MIGRATE-STAGING → STAGING → MIGRATE-PROD → PROD → HEALTH, in order. Each stage starts only after the previous one is green. If an earlier call already finished some stages, resume from the first stage that isn't done. In PROD, ship with the flag OFF (or the smallest gradual-rollout step). Leave turning the flag on to the owner unless the arguments say `enable-flag`.
- A prod migration or prod rollback runs only if the arguments say `approved=prod-migrate` / `approved=prod-rollback`. Otherwise return `NEEDS_APPROVAL`. Previews and staging are always automatic.

Use the commands in the project's CLAUDE.md "Deploy" section. If that section is missing, return `BLOCKED: no deploy commands in CLAUDE.md`.
Return only your STAGE/RESULT block.

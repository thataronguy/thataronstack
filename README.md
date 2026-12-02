# thataronstack

A Claude Code plugin that takes a task from idea to deployed: build, verify, review, PR, deploy, cleanup.

## What it does

Three commands you run:

- `/thataronstack:new-app <name + idea>`: one-time setup for a new repo. Asks for your stack and host, then sets up the GitHub repo, branch protection, CI, tests, preview/staging/prod hosting, feature flags, gitleaks and a `CLAUDE.md`.
- `/thataronstack:feature <task>`: the full loop in its own git worktree. It plans acceptance checks, builds test-first, verifies, reviews, opens a PR and stops so you can merge. After you reply "merged", it deploys and cleans up.
- `/thataronstack:fix <bug>`: same loop, but it starts with a failing test that reproduces the bug. If it can't reproduce the bug, it stops and asks you instead of guessing.

The phase skills each run as a forked subagent and return a short summary. The commands above call them, and you can also run any of them by hand:

| Skill | What it does |
| --- | --- |
| `build` | Writes a failing test, then the smallest change that passes it, then commits locally |
| `verify` | Runs the real app or CLI against the acceptance checks and saves evidence. Read-only. |
| `review` | Reviews the diff for correctness bugs only and flags auth/data changes for a security review |
| `pr` | Pushes the branch, opens the PR and gets CI green. Never merges. |
| `deploy` | Checks the PR preview, or after merge runs migrations, staging, prod and health checks |
| `cleanup` | Removes merged, clean worktrees and branches and stale build folders, then reports the space freed |

## Rules the hooks enforce

These are enforced by hooks, not by prompts:

- No pushes to `main`/`master`. Work goes on a branch and through a PR.
- gitleaks scans the outgoing commits on every `git push` and blocks the push if it finds a secret.
- The verify phase can't edit files, except to save evidence to `.claude/evidence/`.
- Every edited file is formatted (Prettier/Biome, ruff, gofmt, rustfmt, swiftformat, if installed).
- Typecheck and affected tests must pass before Claude finishes a turn. It gives up after 3 failed attempts and tells you.
- On session start, if free disk is under 25 GB or there are more than 4 worktrees, cleanup runs. It only removes work that is merged and clean.

The skills also never merge a PR, and they ask you before a prod migration or a prod rollback.

## Requirements

- [Claude Code](https://docs.claude.com/en/docs/claude-code)
- [`gh`](https://cli.github.com/), logged in (`gh auth login`)
- [`jq`](https://jqlang.org/)
- [`gitleaks`](https://github.com/gitleaks/gitleaks) (`brew install gitleaks`)

## Install

In Claude Code:

```
/plugin marketplace add thataronguy/thataronstack
/plugin install thataronstack@thataronstack
```

## Usage

```
/thataronstack:feature Add a "forgot password" link to the login page that emails a reset link
```

Claude writes the acceptance checks, works in a new worktree, and comes back with something like:

```
PR ready to merge: https://github.com/you/app/pull/42
CI: green  Preview: https://app-pr-42.example.dev  Flag: ff_forgot_password
Reply "merged" after you merge, and I'll deploy and clean up.
```

Merge the PR yourself, reply "merged", and it deploys and cleans up.

## Your project's CLAUDE.md

The skills read your project's `CLAUDE.md` for commands. `new-app` writes one for you. For an existing repo, add these sections with exact commands:

- **Commands**: dev, test, `test:affected`, typecheck, e2e, lint, format, migrate.
- **Deploy**: see below. The deploy phase reads only this section, and stops if it's missing.
- **Flags**: how to add, turn on/off and remove a flag. Flags are named `ff_<slug>`.
- **DB**: each PR only expands the schema (add tables or nullable columns). Drops and renames go in a later PR.

The stop hook runs your `typecheck` and `test:affected` package.json scripts if you have them. For non-JS projects, add a `check-affected` Makefile target.

Example Deploy section:

```markdown
## Deploy
- Preview: Vercel posts the URL as a PR comment. Health: <preview-url>/health
- Staging: auto-deploys from main. Health: https://staging.example.com/health
- Prod promote: `vercel promote <staging-deployment-url>`
- Gradual rollout: <your host's rollout command, or "none, flag-gated">
- Rollback: `vercel rollback <previous-deployment-url>`
- Flag on/off: <your flag provider's command or dashboard steps>
- Migrate staging: `DATABASE_URL=$STAGING_DATABASE_URL npm run migrate`
- Migrate prod: `DATABASE_URL=$PROD_DATABASE_URL npm run migrate`
- Health: https://example.com/health
```

Replace these with whatever your host and tools actually use. The deploy phase runs only the commands written here.

## License

MIT

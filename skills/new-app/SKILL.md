---
name: new-app
description: One-time setup for a brand-new repo - GitHub repo and protection, CI, tests, hosting (preview/staging/prod), flags, gitleaks, CLAUDE.md.
argument-hint: <app name and one-line idea>
disable-model-invocation: true
---

# New app: $ARGUMENTS

One-time bootstrap. Never push to main after step 2, and never merge. Keep messages short.

## 1. Ask first (one AskUserQuestion call, then decide nothing else without asking)
- **Stack**: e.g. Next.js + TS, Expo/React Native, SwiftUI, Hono/Workers API, Python/FastAPI, other.
- **Host**: e.g. Vercel, Cloudflare, Fly, Railway, App Store/TestFlight + backend host.
- **Database** (or none): e.g. Postgres (Neon/Supabase), D1, SQLite, none.
- **Feature flags**: e.g. Vercel Flags / Edge Config, PostHog, Statsig, or a simple env-backed flags module.
Also confirm the repo name and visibility (private by default) and the package manager.

## 2. GitHub repo + protection
- `gh repo create <owner>/<name> --private --add-readme --clone`. The README seeds `main` remotely, so nothing gets pushed to main locally. Work in the clone.
- Protect `main` (`gh api -X PUT repos/<o>/<r>/branches/main/protection`): require a PR, 0 approvals (the owner merges their own), required status checks `ci` (strict, up to date), no force pushes, no deletions, linear history. If the API returns 403 (private repo on a free plan), report it and tell the owner the options: make the repo public or upgrade. Don't skip silently.
- Allow auto-delete of head branches: `gh repo edit --delete-branch-on-merge`.
- `git switch -c chore/bootstrap`. Everything below goes on this branch.

## 3. Project + test tooling
- Scaffold with the stack's official generator, non-interactive flags.
- Unit tests (Vitest / pytest / XCTest) plus one sample test. E2E for web (Playwright) with one smoke test.
- package.json scripts (or Makefile targets for non-JS) that the plugin's hooks call:
  - `typecheck` → e.g. `tsc --noEmit`
  - `test:affected` → e.g. `vitest run --changed origin/main --passWithNoTests` (non-JS: a Makefile `check-affected` target)
  - `test`, `e2e`, `lint`, `format`
- Formatter config (Prettier or Biome; ruff; swiftformat). The PostToolUse hook picks it up automatically.
- `.gitignore`: add `.claude/worktrees/`, `.claude/evidence/`, `.env*` (but not `.env.example`), and the build dirs (`.next`, `.turbo`, `dist`).

## 4. CI: `.github/workflows/ci.yml`
- `on: pull_request` + `push: branches: [main]`.
- `concurrency: { group: ci-${{ github.ref }}, cancel-in-progress: true }`.
- Dependency cache via `actions/setup-node` `cache:` (or setup-python / SPM cache), plus a build cache (`.next/cache`, turbo).
- **Affected-only**: turbo monorepo → `turbo run lint typecheck test --affected`; single package → a `dorny/paths-filter` job gates e2e/heavy jobs; unit tests use `--changed origin/${{ github.base_ref }}` on PRs, everything on main.
- Jobs: `gitleaks` (gitleaks/gitleaks-action, full history on PR), `lint`, `typecheck`, `test`, `e2e` (only if UI paths changed). Add a final aggregator job named **`ci`** that `needs:` all of them and is the single required check (skipped jobs count as pass).
- Pin action versions to major tags.

## 5. Hosting: preview, staging, prod
Set these up with the chosen host's CLI and get the owner to log in where needed (`! vercel login`, `! wrangler login`, …):
- **Preview**: one per PR, with the URL posted to the PR (Vercel/Cloudflare Pages Git integration, or a CI deploy job that comments the URL).
- **Staging**: auto-deploys from `main`.
- **Prod**: promoted from staging (manual promote or tag), with **gradual rollout** if the host supports it (Vercel rolling releases, Cloudflare gradual deployments), else flag-gated.
- A `/health` endpoint (or equivalent) that checks the app and its DB connection.
- Secrets go in the host's env store, never in the repo. Write `.env.example` with names only.
- DB: a migration tool with separate staging/prod URLs, plus a `migrate` script. Document the expand → contract rule.

## 6. Feature flags
Add the chosen flag provider with a typed helper (`isEnabled("ff_x", ctx)`), default-off semantics, and a local override for dev and tests. Add one example flag and a test of both states.

## 7. gitleaks
- `.gitleaks.toml` that extends the default rules, plus an allowlist for `.env.example` and test fixtures.
- Confirm the local binary exists: `command -v gitleaks || brew install gitleaks` (ask before installing). The plugin's push hook needs it.
- Run `gitleaks git --no-banner .` once. It must be clean.

## 8. CLAUDE.md (under 200 lines)
Write it with these sections, each with exact commands:
- **Stack**: one line per piece.
- **Commands**: dev, test, test:affected, typecheck, e2e, lint, format, migrate.
- **Deploy**: preview (how to find the URL), staging, prod promote, gradual rollout, **rollback** command, flag on/off command, health check URL for each environment. The deploy-watcher agent reads only this section.
- **Flags**: how to add one, naming `ff_<slug>`, how to remove one.
- **DB**: expand-only per PR; contract in a later PR after prod has been on the new code.
- **Rules**: never push to main; the owner merges; unfinished work goes behind a flag; tests first.
Keep it terse. No prose about the app idea beyond 2 lines.

## 9. Land it
Invoke `thataronstack:verify` (app boots, sample tests pass, `/health` OK locally), then `thataronstack:pr` with the bootstrap summary, then `thataronstack:deploy stage=preview`.
Stop and tell the owner:
```
Bootstrap PR: <url>  CI: <status>  Preview: <url>
Protection: <ok | not available: reason>
Merge it, then run /thataronstack:feature <first feature>.
```

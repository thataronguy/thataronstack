#!/usr/bin/env bash
# PreToolUse (Bash): on `git push`, block pushes to main/master and run gitleaks on outgoing commits.
source "$(dirname "$0")/lib.sh"
cmd=$(jq -r '.tool_input.command // empty')
printf '%s' "$cmd" | grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-C[[:space:]]+[^[:space:]]+)?[[:space:]]+push\b' || exit 0

block() { echo "BLOCKED: $*" >&2; exit 2; }

d=$(default_branch)
cur=$(git branch --show-current 2>/dev/null)
printf '%s' "$cmd" | grep -Eq "(:|[[:space:]])(refs/heads/)?($d|main|master)([[:space:]]|$)" && block "never push to $d. Push a feature branch and open a PR."
[ "$cur" = "$d" ] && ! printf '%s' "$cmd" | grep -Eq 'push[[:space:]]+[^-[:space:]]+[[:space:]]+[^[:space:]]' \
  && block "current branch is $d. Create a feature branch first."

command -v gitleaks >/dev/null || block "gitleaks not installed. Run: brew install gitleaks"

# Scan only commits not yet on the remote; fall back to the whole branch vs base.
if git rev-parse --verify --quiet '@{u}' >/dev/null; then range='@{u}..HEAD'; else range="$(base_ref)..HEAD"; fi
git rev-parse --verify --quiet "${range%%..*}" >/dev/null || range=HEAD
out=$(gitleaks git --no-banner --redact --log-opts="$range" . 2>&1) || {
  printf '%s\n' "$out" | tail -n 60 >&2
  block "gitleaks found secrets in $range. Remove them (and rewrite the commit) before pushing."
}
exit 0

#!/usr/bin/env bash
# Print branch context + diff vs base for review/verify. Capped to keep context small.
source "$(dirname "$0")/lib.sh"
git rev-parse --show-toplevel >/dev/null 2>&1 || { echo "(not a git repo)"; exit 0; }
base=$(base_ref)
echo "branch: $(git branch --show-current)  base: $base  dir: $(pwd)"
git --no-pager diff --stat "$base"...HEAD | tail -n 40
[ -n "$(git status --porcelain | head -1)" ] && { echo "uncommitted:"; git status --short | head -n 30; }
[ "${1:-}" = "--stat" ] && exit 0
lines=${DIFF_MAX_LINES:-2500}
git --no-pager diff -U5 "$base" -- . ':(exclude)*.lock' ':(exclude)*-lock.json' ':(exclude)*-lock.yaml' >"${TMPDIR:-/tmp}/tas-diff.$$"
total=$(wc -l <"${TMPDIR:-/tmp}/tas-diff.$$")
head -n "$lines" "${TMPDIR:-/tmp}/tas-diff.$$"
[ "$total" -gt "$lines" ] && echo "... diff truncated at $lines of $total lines; Read the remaining files directly."
rm -f "${TMPDIR:-/tmp}/tas-diff.$$"

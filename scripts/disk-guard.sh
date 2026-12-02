#!/usr/bin/env bash
# SessionStart: silent unless free disk < 25 GB or > 4 linked worktrees; then runs cleanup.
source "$(dirname "$0")/lib.sh"
git rev-parse --show-toplevel >/dev/null 2>&1 || exit 0
gb=$(free_gb)
wts=$(( $(git worktree list 2>/dev/null | wc -l) - 1 ))
[ "$gb" -lt 25 ] || [ "$wts" -gt 4 ] || exit 0
echo "disk-guard: ${gb} GB free, ${wts} worktrees. Running cleanup."
"$(dirname "$0")/cleanup.sh"

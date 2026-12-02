#!/usr/bin/env bash
# Stop hook: typecheck + affected tests. Silent on pass. On fail: last 100 lines to stderr, exit 2.
# Projects can override by defining package.json scripts "typecheck" and "test:affected".
source "$(dirname "$0")/lib.sh"
input=$(cat)
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$root" || exit 0
base=$(base_ref)

# Nothing changed vs base and working tree clean → nothing to check.
if git diff --quiet "$base"...HEAD 2>/dev/null && git diff --quiet HEAD 2>/dev/null \
   && [ -z "$(git ls-files --others --exclude-standard | head -1)" ]; then exit 0; fi

# Loop guard: give up blocking after 3 consecutive failed stops in one session.
sid=$(printf '%s' "$input" | jq -r '.session_id // "x"')
guard="${TMPDIR:-/tmp}/thataronstack-stop-$sid"

has_script() { [ -f package.json ] && jq -e --arg s "$1" '.scripts[$s]' package.json >/dev/null 2>&1; }
pm() { if [ -f pnpm-lock.yaml ]; then echo pnpm; elif [ -f bun.lockb ] || [ -f bun.lock ]; then echo bun; elif [ -f yarn.lock ]; then echo yarn; else echo npm; fi; }
bin=node_modules/.bin

fail=0; log=$(mktemp)
step() { "$@" >>"$log" 2>&1 || fail=1; }

if [ -f package.json ]; then
  P=$(pm)
  if has_script typecheck; then step "$P" run -s typecheck
  elif [ -f tsconfig.json ] && [ -x "$bin/tsc" ]; then step "$bin/tsc" --noEmit -p .
  fi
  if has_script test:affected; then step "$P" run -s test:affected
  elif [ -x "$bin/vitest" ]; then step "$bin/vitest" run --changed "$base" --passWithNoTests
  elif [ -x "$bin/jest" ]; then step "$bin/jest" --changedSince="$base" --passWithNoTests
  fi
elif [ -f pyproject.toml ]; then
  command -v pyright >/dev/null && step pyright
  command -v pytest >/dev/null && step pytest -q -x --lf
elif [ -f Makefile ] && grep -q '^check-affected:' Makefile; then
  step make -s check-affected
fi

if [ $fail -eq 0 ]; then rm -f "$guard" "$log"; exit 0; fi

n=$(( $(cat "$guard" 2>/dev/null || echo 0) + 1 )); echo $n >"$guard"
if [ $n -gt 3 ]; then
  echo "Checks still failing after 3 attempts; stopping. Report this to the owner." >&2
  rm -f "$guard" "$log"; exit 0
fi
{ echo "Typecheck/tests failed (attempt $n/3). Fix before finishing:"; tail -n 100 "$log"; } >&2
rm -f "$log"; exit 2

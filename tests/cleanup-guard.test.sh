#!/usr/bin/env bash
# shellcheck disable=SC2016  # the checks at the end are eval'd on purpose
# Proves scripts/cleanup.sh keeps the copies it must keep and still deletes a finished one. Everything happens in a throwaway
# repo under a temp folder, with a fake T3 record and stub gh + xcrun, so no real copy, branch, T3 thread or GitHub call is touched.
#
#   bash tests/cleanup-guard.test.sh
set -euo pipefail

script="$(cd "$(dirname "$0")/.." && pwd)/scripts/cleanup.sh"
tmp="$(mktemp -d)"; tmp="$(cd "$tmp" && pwd -P)"
trap 'rm -rf "$tmp"' EXIT
git() { command git -c user.name=Test -c user.email=test@example.com -c commit.gpgsign=false -c init.defaultBranch=main "$@"; }

# a remote, a main checkout, and main pushed
git init -q --bare "$tmp/origin.git"
git clone -q "$tmp/origin.git" "$tmp/repo" 2>/dev/null
cd "$tmp/repo"
git commit -q --allow-empty -m "first"
git push -q origin main

old() { touch -t 202601010000 "$1/.git"; }  # back-date the copy's creation to 1 January
add() { git worktree add -q -b "$1" "$tmp/wt/$1" origin/main 2>/dev/null; }

add new-copy                                                   # (a) made just now, sits at main: looks merged
add dirty-copy;    old "$tmp/wt/dirty-copy";    echo x > "$tmp/wt/dirty-copy/notes.txt"                    # (b) unsaved file
add unpushed-copy; old "$tmp/wt/unpushed-copy"; git -C "$tmp/wt/unpushed-copy" commit -q --allow-empty -m "local only" # (c)
add t3-copy;       old "$tmp/wt/t3-copy"                       # (d) a running T3 thread owns it
add merged-copy                                                # old, clean, merged: must go
git -C "$tmp/wt/merged-copy" commit -q --allow-empty -m "merged work"
git -C "$tmp/wt/merged-copy" push -q origin merged-copy:main
old "$tmp/wt/merged-copy"

# fake T3 record: t3-copy has an active session, an idle thread points at merged-copy
sqlite3 "$tmp/t3.sqlite" "
  create table orchestration_v2_projection_threads (thread_id text, payload_json text, deleted_at text);
  create table orchestration_v2_projection_provider_threads (thread_id text, status text);
  create table orchestration_v2_projection_runs (thread_id text, status text);
  insert into orchestration_v2_projection_threads values ('t1', json_object('worktreePath', '$tmp/wt/t3-copy'), null),
                                                         ('t2', json_object('worktreePath', '$tmp/wt/merged-copy'), null);
  insert into orchestration_v2_projection_provider_threads values ('t1', 'active'), ('t2', 'idle');
  insert into orchestration_v2_projection_runs values ('t2', 'completed');"

# stub gh (no merged PRs, no network) and xcrun (never touch real simulators)
mkdir "$tmp/bin"; printf '#!/bin/sh\nexit 1\n' > "$tmp/bin/gh"; cp "$tmp/bin/gh" "$tmp/bin/xcrun"; chmod +x "$tmp/bin/gh" "$tmp/bin/xcrun"

[ "$(git rev-parse --path-format=absolute --git-common-dir)" = "$tmp/repo/.git" ] || { echo "not in the throwaway repo" >&2; exit 1; }
export T3_STATE_DB="$tmp/t3.sqlite" PATH="$tmp/bin:$PATH"


echo "--- run (throwaway repo only)"; out="$(bash "$script")"; echo "$out"

fail=0
expect() { if eval "$2"; then echo "ok    $1"; else echo "FAIL  $1"; fail=1; fi; }
echo "--- checks"
expect "(a) new copy kept"          '[ -d "$tmp/wt/new-copy" ] && grep -q "new-copy: made less than 2 hours ago" <<<"$out"'
expect "(b) unsaved copy kept"      '[ -d "$tmp/wt/dirty-copy" ] && grep -q "dirty-copy: uncommitted changes" <<<"$out"'
expect "(c) unpushed copy kept"     '[ -d "$tmp/wt/unpushed-copy" ] && grep -q "unpushed-copy: not merged (unpushed: 1)" <<<"$out"'
expect "(d) T3 thread's copy kept"  '[ -d "$tmp/wt/t3-copy" ] && grep -q "t3-copy: a running T3 thread owns it" <<<"$out"'
expect "old merged copy deleted"    '[ ! -d "$tmp/wt/merged-copy" ] && grep -q "removed: worktree .*/wt/merged-copy" <<<"$out"'
exit "$fail"

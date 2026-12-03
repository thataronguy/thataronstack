#!/usr/bin/env bash
# Remove merged+clean worktrees, merged branches, stale build dirs, unavailable simulators.
# Never touches anything with uncommitted, untracked or unpushed work, a worktree made in the last 2 hours,
# or one a running Claude session or T3 thread is using. Prints a short report.
source "$(dirname "$0")/lib.sh"
root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "cleanup: not a git repo"; exit 0; }
main_wt=$(git worktree list --porcelain | awk 'NR==1 {print $2}')
cd "$main_wt" || exit 0
before=$(free_kb "$main_wt")
d=$(default_branch)
git fetch --prune --quiet origin 2>/dev/null
base=$(base_ref)
removed=(); kept=()
have_gh=$(command -v gh >/dev/null && gh auth status >/dev/null 2>&1 && echo 1)

# merged <branch> <sha>: true if sha is in base, or it is the head of a merged PR (squash/rebase merges).
merged() {
  git merge-base --is-ancestor "$2" "$base" 2>/dev/null && return 0
  [ -n "$have_gh" ] && [ -n "$1" ] || return 1
  gh pr list --head "$1" --state merged --json headRefOid -q '.[].headRefOid' 2>/dev/null | grep -qx "$2"
}

# Is a live claude process using this directory?
claude_cwds=$(pids=$(pgrep -x claude | paste -sd, -); [ -n "$pids" ] && lsof -a -d cwd -p "$pids" -Fn 2>/dev/null | sed -n 's/^n//p')
in_use() { printf '%s\n' "$claude_cwds" | grep -q "^$1\(/\|\$\)"; }

# Worktrees owned by a running T3 thread (T3's own records, read-only). If they can't be read, keep every worktree.
t3db="${T3_STATE_DB:-$HOME/.t3/userdata/statev2.sqlite}"; t3_paths=""; t3_unknown=""
[ -f "$t3db" ] && { t3_paths=$(sqlite3 -readonly "$t3db" "select json_extract(payload_json, '$.worktreePath') from orchestration_v2_projection_threads t
  where deleted_at is null and (exists (select 1 from orchestration_v2_projection_provider_threads p where p.thread_id = t.thread_id and p.status = 'active')
    or exists (select 1 from orchestration_v2_projection_runs r where r.thread_id = t.thread_id and r.status = 'running'))" 2>/dev/null) || t3_unknown=1; }
# Made in the last 2 hours? A brand-new worktree sits at main, so it looks merged.
is_new() { [ -n "$(find "$1/.git" -maxdepth 0 -mmin -120 2>/dev/null)" ]; }

# --- worktrees ---
while IFS=$'\t' read -r path sha branch locked; do
  [ "$path" = "$main_wt" ] && continue
  name=${path#"$main_wt"/}
  [ -d "$path" ] || continue
  in_use "$path" && { kept+=("$name: Claude session still running in it"); continue; }
  is_new "$path" && { kept+=("$name: made less than 2 hours ago"); continue; }
  [ -n "$t3_unknown" ] && { kept+=("$name: could not read T3's threads"); continue; }
  printf '%s\n' "$t3_paths" | grep -qxF "$path" && { kept+=("$name: a running T3 thread owns it"); continue; }
  if [ -n "$(git -C "$path" status --porcelain 2>/dev/null | head -1)" ]; then kept+=("$name: uncommitted changes"); continue; fi
  if ! merged "$branch" "$sha"; then
    ahead=$(git -C "$path" rev-list --count '@{u}..HEAD' 2>/dev/null || echo "no upstream")
    kept+=("$name: not merged (unpushed: $ahead)"); continue
  fi
  [ "$locked" = 1 ] && git worktree unlock "$path" 2>/dev/null  # lock owner is gone (checked above)
  if git worktree remove "$path" 2>/dev/null; then
    removed+=("worktree $name")
    [ -n "$branch" ] && [ "$branch" != "$d" ] && git branch -D "$branch" >/dev/null 2>&1 && removed+=("branch $branch")
  else
    kept+=("$name: git worktree remove refused")
  fi
done < <(git worktree list --porcelain | awk '
  /^worktree /{if(p)print p"\t"s"\t"b"\t"l; p=substr($0,10); s=""; b=""; l=0}
  /^HEAD /{s=$2} /^branch /{b=substr($2,12)} /^locked/{l=1}
  END{if(p)print p"\t"s"\t"b"\t"l}')
git worktree prune

# --- merged local branches not checked out anywhere ---
checked_out=$(git worktree list --porcelain | sed -n 's#^branch refs/heads/##p')
while read -r b sha; do
  [ "$b" = "$d" ] && continue
  printf '%s\n' "$checked_out" | grep -qx "$b" && continue
  if merged "$b" "$sha"; then git branch -D "$b" >/dev/null 2>&1 && removed+=("branch $b")
  else
    up=$(git rev-list --count "$b@{u}..$b" 2>/dev/null)
    [ "${up:-1}" != 0 ] && kept+=("branch $b: unmerged/unpushed commits")
  fi
done < <(git for-each-ref --format='%(refname:short) %(objectname)' refs/heads)

# --- build dirs: ignored, untracked, untouched for 60+ min (don't kill a running dev server) ---
while read -r wt; do
  while IFS= read -r dir; do
    rel=${dir#"$wt"/}
    git -C "$wt" check-ignore -q "$rel" || continue
    [ -z "$(git -C "$wt" ls-files "$rel" | head -1)" ] || continue
    [ -z "$(find "$dir" -maxdepth 2 -mmin -60 -print -quit)" ] || { kept+=("$rel: modified <60 min ago"); continue; }
    rm -rf "$dir" && removed+=("$rel")
  done < <(find "$wt" -maxdepth 4 \( -name node_modules -o -name .git -o -path '*/.claude/worktrees' \) -prune -o \
             -type d \( -name .next -o -name .turbo -o -name dist \) -print -prune 2>/dev/null)
done < <(git worktree list --porcelain | sed -n 's/^worktree //p')

# --- iOS simulators ---
command -v xcrun >/dev/null && xcrun simctl delete unavailable >/dev/null 2>&1 && removed+=("unavailable simulators")

after=$(free_kb "$main_wt")
awk -v a="$after" -v b="$before" 'BEGIN{g=(a-b)/1048576; if(g<0)g=0; printf "cleanup: freed %.1f GB, %d GB free\n", g, a/1048576}'
[ ${#removed[@]} -gt 0 ] && printf '  removed: %s\n' "${removed[@]}"
[ ${#kept[@]} -gt 0 ] && printf '  kept:    %s\n' "${kept[@]}"
exit 0

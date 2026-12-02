# Shared helpers. Sourced, not executed.

# Default branch name (main unless origin says otherwise).
default_branch() {
  local b
  b=$(git symbolic-ref --quiet --short refs/remotes/origin/HEAD 2>/dev/null) && { echo "${b#origin/}"; return; }
  for b in main master; do git show-ref --verify --quiet "refs/heads/$b" && { echo "$b"; return; }; done
  echo main
}

# Ref to compare against: origin/<default> if fetched, else local <default>.
base_ref() {
  local d; d=$(default_branch)
  git rev-parse --verify --quiet "origin/$d" >/dev/null && echo "origin/$d" || echo "$d"
}

# Free GB on the volume holding $1 (default $HOME).
free_gb() { df -k "${1:-$HOME}" | awk 'NR==2 {printf "%d", $4/1048576}'; }
free_kb() { df -k "${1:-$HOME}" | awk 'NR==2 {print $4}'; }

# Run a command, print only the last 100 lines if it fails. Returns its status.
run_quiet() {
  local out rc
  out=$("$@" 2>&1); rc=$?
  [ $rc -ne 0 ] && { echo "✗ $*"; printf '%s\n' "$out" | tail -n 100; }
  return $rc
}

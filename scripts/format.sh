#!/usr/bin/env bash
# PostToolUse (Edit|Write|MultiEdit): format the touched file. Silent unless the formatter fails.
f=$(jq -r '.tool_input.file_path // empty')
[ -n "$f" ] && [ -f "$f" ] || exit 0
cd "$(dirname "$f")" || exit 0
root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
bin="$root/node_modules/.bin"

fmt() { out=$("$@" 2>&1) || { echo "format failed: $*" >&2; echo "$out" | tail -n 20 >&2; exit 1; }; }

case "$f" in
  *.ts|*.tsx|*.js|*.jsx|*.mjs|*.cjs|*.json|*.css|*.scss|*.md|*.mdx|*.html|*.yml|*.yaml)
    if   [ -x "$bin/biome" ] && [ -f "$root/biome.json" -o -f "$root/biome.jsonc" ]; then fmt "$bin/biome" format --write "$f"
    elif [ -x "$bin/prettier" ]; then fmt "$bin/prettier" --write --log-level warn "$f"
    fi ;;
  *.py)    command -v ruff >/dev/null && fmt ruff format -q "$f" ;;
  *.swift) command -v swiftformat >/dev/null && fmt swiftformat --quiet "$f" ;;
  *.go)    command -v gofmt >/dev/null && fmt gofmt -w "$f" ;;
  *.rs)    command -v rustfmt >/dev/null && fmt rustfmt -q "$f" ;;
esac
exit 0

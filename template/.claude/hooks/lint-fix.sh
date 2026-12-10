#!/usr/bin/env bash
# PostToolUse: runs LINT_FIX_CMD on the file just written. Never blocks.
# The command is not eval'd: it is split into words and every word must be on an allowlist
# (package runner + eslint/biome/prettier + flags), so the config cannot run arbitrary code.
set -uo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
file=$(hook_file_path)
[ -z "$file" ] || [ -z "${LINT_FIX_CMD:-}" ] && exit 0
[ -f "$file" ] && has_code_ext "$file" || exit 0

read -r -a cmd <<< "$LINT_FIX_CMD"
for word in "${cmd[@]}"; do
  case "$word" in
    pnpm|npm|npx|yarn|bun|bunx|exec|eslint|biome|@biomejs/biome|prettier|check|format|lint) ;;
    --*|-?) [[ $word =~ ^-[-A-Za-z0-9=,.]+$ ]] || { echo "lint-fix: rejected word '$word' in LINT_FIX_CMD" >&2; exit 0; } ;;
    *) echo "lint-fix: rejected word '$word' in LINT_FIX_CMD (allowed: package runner + eslint/biome/prettier + flags)" >&2; exit 0 ;;
  esac
done

cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
"${cmd[@]}" "$file" >/dev/null 2>&1
exit 0

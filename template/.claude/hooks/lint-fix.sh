#!/usr/bin/env bash
# PostToolUse: runs LINT_FIX_CMD on the file just written. Never blocks.
# The command is not eval'd and must be one of a fixed set of presets (package runner + eslint,
# biome or prettier with their fix flag), so the config cannot run arbitrary code or plugins.
set -uo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
file=$(hook_file_path)
[ -z "$file" ] || [ -z "${LINT_FIX_CMD:-}" ] && exit 0
[ -f "$file" ] && has_code_ext "$file" || exit 0

allowed=0
for runner in "pnpm exec" "npx" "yarn" "bunx" "bun x"; do
  for tool in "eslint --fix" "biome check --write" "prettier --write"; do
    [ "$LINT_FIX_CMD" = "$runner $tool" ] && allowed=1
  done
done
if [ "$allowed" != "1" ]; then
  echo "lint-fix: LINT_FIX_CMD '$LINT_FIX_CMD' is not a supported preset; skipped." >&2
  echo "Use '<pnpm exec|npx|yarn|bunx|bun x> <eslint --fix|biome check --write|prettier --write>'." >&2
  exit 0
fi

case "$file" in -*) exit 0 ;; esac  # a path must never be read as a flag
read -r -a cmd <<< "$LINT_FIX_CMD"
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
"${cmd[@]}" "$file" >/dev/null 2>&1
exit 0

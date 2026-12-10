#!/usr/bin/env bash
# PostToolUse: runs LINT_FIX_CMD on the file just written. Never blocks.
set -uo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
file=$(hook_file_path)
[ -z "$file" ] || [ -z "${LINT_FIX_CMD:-}" ] && exit 0
[ -f "$file" ] && has_code_ext "$file" || exit 0
cd "${CLAUDE_PROJECT_DIR:-.}" || exit 0
eval "$LINT_FIX_CMD \"\$file\"" >/dev/null 2>&1
exit 0

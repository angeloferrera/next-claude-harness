#!/usr/bin/env bash
# PreToolUse: blocks Edit/Write on secrets and keys (PROTECTED_FILES in harness.env).
# Exit 2 cancels the tool call and shows the reason to Claude.
set -uo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
file=$(hook_file_path)
[ -z "$file" ] && exit 0
check_protected "$file" || exit 2
exit 0

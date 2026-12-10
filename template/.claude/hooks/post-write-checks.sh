#!/usr/bin/env bash
# PostToolUse: file size, opening comment, personal data in logs, client-side secrets, leftovers,
# hard-coded colors, i18n key parity.
# The write is kept; exit 2 sends the findings back to Claude so it fixes them right away.
set -uo pipefail
# shellcheck source=lib.sh
. "$(dirname "$0")/lib.sh"
file=$(hook_file_path)
[ -z "$file" ] && exit 0
status=0
check_size "$file" || status=2
check_pii_logs "$file" || status=2
check_client_secrets "$file" || status=2
check_cleanliness "$file" || status=2
check_header_comment "$file" || status=2
check_i18n_parity "$file" || status=2
check_tailwind_colors "$file" || status=2
exit "$status"

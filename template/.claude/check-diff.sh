#!/usr/bin/env bash
# Runs the hook checks (size, personal data in logs, client secrets, colors) on every changed or
# new file, lists new "use server" files to review for auth, and says whether the full gate is needed.
# Used by the pr-check skill.
set -uo pipefail
cd "$(dirname "$0")/.." || exit 1
export CLAUDE_PROJECT_DIR="$PWD"
# shellcheck source=hooks/lib.sh
. .claude/hooks/lib.sh

changed=$( (git diff --name-only --diff-filter=ACMR HEAD 2>/dev/null; git ls-files --others --exclude-standard) | sort -u)
if [ -z "$changed" ]; then
  echo "No changed files."
  exit 0
fi

status=0
needs_full=0
while IFS= read -r f; do
  [ -f "$f" ] || continue
  check_size "$PWD/$f" || status=1
  check_pii_logs "$PWD/$f" || status=1
  check_client_secrets "$PWD/$f" || status=1
  check_cleanliness "$PWD/$f" || status=1
  check_header_comment "$PWD/$f" || status=1
  check_i18n_parity "$PWD/$f" || status=1
  if [[ $f == src/app/* || $f == src/components/* || $f == app/* || $f == components/* ]]; then
    user_visible=1
  fi
  check_tailwind_colors "$PWD/$f" || status=1
  matches_any "$f" "${FULL_GATE_TRIGGERS:-}" && needs_full=1
  if has_code_ext "$f" && grep -qE "^[[:space:]]*['\"]use server['\"]" "$f"; then
    entry_points="${entry_points:-}  $f (Server Actions)"$'\n'
  elif [[ $f == */route.ts || $f == */route.js || $f == */page.tsx || $f == */page.jsx ]]; then
    entry_points="${entry_points:-}  $f"$'\n'
  fi
done <<< "$changed"

if [ -n "${entry_points:-}" ]; then
  echo "ENTRY_POINTS: confirm each one authenticates, authorizes and parses input with Zod first:"
  printf '%s' "$entry_points"
fi

[ "$needs_full" = "1" ] && echo "FULL_GATE: the diff touches routes, config or dependencies → run .claude/gate.sh --full"
if [ "${user_visible:-0}" = "1" ] && ! grep -qx 'CHANGELOG.md' <<< "$changed"; then
  echo "CHANGELOG: UI files changed but CHANGELOG.md did not → run /make-changelog if users will notice."
fi
[ "$status" = "0" ] && echo "Diff checks green."
exit "$status"

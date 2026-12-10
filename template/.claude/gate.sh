#!/usr/bin/env bash
# The single definition of "done": runs GATE from harness.env, plus GATE_FULL with --full.
# CLAUDE.md, agents, commands and pr-check all call this script instead of repeating commands.
# GATE is eval'd on purpose (it is a shell command line); harness.env itself is read as data and
# protected from Claude's edits by the block-protected hook.
set -euo pipefail
cd "$(dirname "$0")/.."
export CLAUDE_PROJECT_DIR="$PWD"
# shellcheck source=hooks/lib.sh
. .claude/hooks/lib.sh

if [ -z "${GATE:-}" ]; then
  echo "GATE is empty in .claude/harness.env: define what must pass before work is done." >&2
  exit 1
fi

echo "→ $GATE"
eval "$GATE"

if [ "${1:-}" = "--full" ] && [ -n "${GATE_FULL:-}" ]; then
  echo "→ $GATE_FULL"
  eval "$GATE_FULL"
fi

echo "Gate green."

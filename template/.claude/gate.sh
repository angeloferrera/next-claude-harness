#!/usr/bin/env bash
# The single definition of "done": runs GATE from harness.env, plus GATE_FULL with --full.
# CLAUDE.md, agents, commands and pr-check all call this script instead of repeating commands.
set -euo pipefail
cd "$(dirname "$0")/.."
# shellcheck source=harness.env
. .claude/harness.env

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

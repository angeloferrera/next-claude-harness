#!/usr/bin/env bash
# Installs the harness into a Next.js project: copies template/, detects the package manager and
# scripts, fills the placeholders. Never overwrites: existing files get a .harness-new sibling.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: install.sh [options] [target-dir]

Options:
  --name <name>          Project name (default: "name" in package.json, or the folder name)
  --description <text>   One-sentence description of the product
  --prefix <PREFIX>      Task id prefix for plans, e.g. APP → APP-001 (default: TASK)
  --force                Overwrite existing files instead of writing .harness-new copies
  --yes                  Do not ask questions, use defaults and flags
  -h, --help             Show this help
EOF
}

KIT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET="." NAME="" DESCRIPTION="" PREFIX="" FORCE=0 YES=0
while [ $# -gt 0 ]; do
  case "$1" in
    --name) NAME=$2; shift 2 ;;
    --description) DESCRIPTION=$2; shift 2 ;;
    --prefix) PREFIX=$2; shift 2 ;;
    --force) FORCE=1; shift ;;
    --yes) YES=1; shift ;;
    -h|--help) usage; exit 0 ;;
    -*) echo "Unknown option: $1" >&2; usage; exit 1 ;;
    *) TARGET=$1; shift ;;
  esac
done

TARGET="$(cd "$TARGET" && pwd)"
PKG="$TARGET/package.json"
[ -f "$PKG" ] || { echo "No package.json in $TARGET: run this in a Next.js project." >&2; exit 1; }
grep -q '"next"' "$PKG" || echo "Warning: \"next\" is not a dependency in package.json. The harness assumes Next.js." >&2
command -v perl >/dev/null || { echo "perl is required." >&2; exit 1; }
command -v jq >/dev/null || echo "Note: jq not found. Hooks fall back to sed, but installing jq is recommended." >&2

# --- package.json helpers ------------------------------------------------------
pkg_field() { perl -0ne 'print $1 if /"'"$1"'"\s*:\s*"([^"]*)"/' "$PKG"; }
script_cmd() { S="$1" perl -0ne 'if (/"scripts"\s*:\s*\{(.*?)\}/s) { my $s = $1; print $1 if $s =~ /"\Q$ENV{S}\E"\s*:\s*"([^"]*)"/ }' "$PKG"; }
has_script() { [ -n "$(script_cmd "$1")" ]; }
has_dep() { grep -qE "\"$1\"[[:space:]]*:" "$PKG"; }

# --- package manager -------------------------------------------------------------
if [ -f "$TARGET/pnpm-lock.yaml" ]; then PM=pnpm RUN="pnpm" EXEC="pnpm exec"
elif [ -f "$TARGET/yarn.lock" ]; then PM=yarn RUN="yarn" EXEC="yarn"
elif [ -f "$TARGET/bun.lock" ] || [ -f "$TARGET/bun.lockb" ]; then PM=bun RUN="bun run" EXEC="bunx"
else PM=npm RUN="npm run" EXEC="npx"
fi

# --- gate ------------------------------------------------------------------------
gate_parts=()
if has_script test; then
  if [ "$(script_cmd test)" = "vitest" ]; then gate_parts+=("$EXEC vitest run"); else gate_parts+=("$RUN test"); fi
else
  echo "Warning: no \"test\" script. Add Vitest and a test script, then update GATE in .claude/harness.env." >&2
fi
if has_script typecheck; then gate_parts+=("$RUN typecheck")
elif has_script type-check; then gate_parts+=("$RUN type-check")
else gate_parts+=("$EXEC tsc --noEmit")
fi
has_script lint && gate_parts+=("$RUN lint")
GATE=""
for p in "${gate_parts[@]}"; do GATE="${GATE:+$GATE && }$p"; done
GATE_FULL=""
has_script build && GATE_FULL="$RUN build"

LINT_FIX_CMD=""
if has_dep eslint; then LINT_FIX_CMD="$EXEC eslint --fix"
elif has_dep "@biomejs/biome"; then LINT_FIX_CMD="$EXEC biome check --write"
fi

COMMANDS=""
for s in dev test typecheck type-check lint build start; do
  has_script "$s" || continue
  COMMANDS="${COMMANDS}$(printf '%-24s # %s' "$RUN $s" "$(script_cmd "$s")")"$'\n'
done
COMMANDS="${COMMANDS}.claude/gate.sh          # the gate: must be green before work is done"

# --- questions ---------------------------------------------------------------------
[ -z "$NAME" ] && NAME="$(pkg_field name)"
[ -z "$NAME" ] && NAME="$(basename "$TARGET")"
ask() { # ask <var> <question> <default>
  local answer
  if [ "$YES" = "1" ]; then printf -v "$1" '%s' "$3"; return; fi
  read -r -p "$2 [$3]: " answer
  printf -v "$1" '%s' "${answer:-$3}"
}
ask NAME "Project name" "$NAME"
ask DESCRIPTION "One-sentence description" "${DESCRIPTION:-TODO: what this product does and for whom.}"
ask PREFIX "Task id prefix" "${PREFIX:-TASK}"

echo
echo "Package manager : $PM"
echo "Gate            : ${GATE:-<empty>}"
echo "Full gate adds  : ${GATE_FULL:-<nothing>}"
echo "Lint fix        : ${LINT_FIX_CMD:-<disabled>}"
echo

# --- copy and fill -----------------------------------------------------------------------
export H_PROJECT_NAME="$NAME" H_PROJECT_DESCRIPTION="$DESCRIPTION" H_TASK_PREFIX="$PREFIX" \
  H_PACKAGE_MANAGER="$PM" H_GATE="$GATE" H_GATE_FULL="$GATE_FULL" H_LINT_FIX_CMD="$LINT_FIX_CMD" \
  H_COMMANDS="$COMMANDS"

written=() kept=()
while IFS= read -r -d '' src; do
  rel="${src#"$KIT_DIR/template/"}"
  dest="$TARGET/$rel"
  if [ -e "$dest" ] && [ "$FORCE" != "1" ]; then
    dest="$dest.harness-new"
    kept+=("$rel")
  fi
  mkdir -p "$(dirname "$dest")"
  perl -pe 's/\{\{(\w+)\}\}/exists $ENV{"H_$1"} ? $ENV{"H_$1"} : $&/ge' "$src" > "$dest"
  case "$dest" in *.sh|*.sh.harness-new) chmod +x "$dest" ;; esac
  written+=("${dest#"$TARGET/"}")
done < <(find "$KIT_DIR/template" -type f ! -name '.DS_Store' -print0)

echo "Installed ${#written[@]} files into $TARGET."
if [ "${#kept[@]}" -gt 0 ]; then
  echo
  echo "These files already existed and were NOT overwritten. Merge the .harness-new copies by hand:"
  printf '  %s\n' "${kept[@]}"
fi
cat <<EOF

Next steps:
  1. Check .claude/harness.env, then run: .claude/gate.sh
  2. Open Claude Code in the project and run: /fill-claude-md
  3. Fill "Product invariants" in CLAUDE.md yourself: it is the part no tool can guess.
EOF

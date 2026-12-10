#!/usr/bin/env bash
# Installs the harness into a Next.js project: copies template/, detects the package manager and
# scripts, fills the placeholders. Never overwrites: existing files get a .harness-new sibling.
# With --update, refreshes an existing install (see update_file below) and backs up what it replaces.
set -euo pipefail

usage() {
  cat <<'EOF'
Usage: install.sh [options] [target-dir]

Options:
  --update               Update an existing install: refresh kit files (with a backup), add new
                         keys to harness.env keeping your values, write CLAUDE.md/AGENTS.md
                         updates as .harness-new for /merge-harness-update
  --name <name>          Project name (default: "name" in package.json, or the folder name)
  --description <text>   One-sentence description of the product
  --prefix <PREFIX>      Task id prefix for plans, e.g. APP → APP-001 (default: TASK)
  --force                Overwrite existing files instead of writing .harness-new copies
  --yes                  Do not ask questions, use defaults and flags
  -h, --help             Show this help
EOF
}

KIT_DIR="$(cd "$(dirname "$0")" && pwd)"
TARGET="." NAME="" DESCRIPTION="" PREFIX="" FORCE=0 YES=0 UPDATE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --update) UPDATE=1; YES=1; shift ;;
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
if [ "$UPDATE" = "1" ]; then
  [ -f "$TARGET/.claude/harness.env" ] || { echo "No existing install in $TARGET (.claude/harness.env missing). Run without --update." >&2; exit 1; }
  # Reuse the values chosen at install time.
  [ -z "$NAME" ] && NAME="$(sed -n 's/^# AGENTS.md — //p' "$TARGET/AGENTS.md" 2>/dev/null | head -n 1)"
  [ -z "$PREFIX" ] && PREFIX="$(perl -ne 'print $1 and exit if /\*\*([A-Z][A-Z0-9]*)-001/' "$TARGET/docs/plans/_template.md" 2>/dev/null || true)"
fi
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

# Fills placeholders and forces LF line endings (a Windows clone may have converted them to CRLF).
render() { perl -pe 's/\r$//; s/\{\{(\w+)\}\}/exists $ENV{"H_$1"} ? $ENV{"H_$1"} : $&/ge' "$1"; }

# ensure_gitattributes: keeps harness scripts LF in the project, so Windows checkouts stay runnable.
ensure_gitattributes() {
  local f="$TARGET/.gitattributes" line
  for line in '.claude/**/*.sh text eol=lf' '.claude/harness.env text eol=lf'; do
    grep -qxF "$line" "$f" 2>/dev/null || printf '%s\n' "$line" >> "$f"
  done
}

# merge_env <new-rendered> <existing>: appends keys missing from the existing harness.env, with the
# comment lines right above them. Existing values are never changed.
merge_env() {
  local line comments="" added=""
  while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
      \#*) comments="${comments}${line}"$'\n' ;;
      "") comments="" ;;
      *=*)
        if ! grep -q "^${line%%=*}=" "$2"; then added="${added}${comments}${line}"$'\n'; fi
        comments="" ;;
    esac
  done < "$1"
  [ -z "$added" ] && return 1
  printf '\n# --- Added by harness update on %s ---\n%s' "$(date +%Y-%m-%d)" "$added" >> "$2"
}

BACKUP_DIR="$TARGET/.harness-backup/$(date +%Y%m%d-%H%M%S)"
written=() kept=() updated=() unchanged=() backed_up=0
tmp=$(mktemp)
trap 'rm -f "$tmp"' EXIT

# update_file <rel> <rendered-tmp>: how --update treats each kind of file.
update_file() {
  local rel=$1 new=$2 dest="$TARGET/$1"
  if [ ! -e "$dest" ]; then
    mkdir -p "$(dirname "$dest")"; cp "$new" "$dest"; written+=("$rel"); return
  fi
  if cmp -s "$new" "$dest"; then unchanged+=("$rel"); return; fi
  case "$rel" in
    CLAUDE.md|AGENTS.md|.claude/settings.json)
      cp "$new" "$dest.harness-new"; kept+=("$rel") ;;
    .claude/harness.env)
      if merge_env "$new" "$dest"; then updated+=("$rel (new keys added, your values kept)"); else unchanged+=("$rel"); fi ;;
    *)
      mkdir -p "$(dirname "$BACKUP_DIR/$rel")"; cp "$dest" "$BACKUP_DIR/$rel"; backed_up=1
      cp "$new" "$dest"; updated+=("$rel") ;;
  esac
}

while IFS= read -r -d '' src; do
  rel="${src#"$KIT_DIR/template/"}"
  render "$src" > "$tmp"
  if [ "$UPDATE" = "1" ]; then
    update_file "$rel" "$tmp"
  else
    dest="$TARGET/$rel"
    if [ -e "$dest" ] && [ "$FORCE" != "1" ]; then dest="$dest.harness-new"; kept+=("$rel"); fi
    mkdir -p "$(dirname "$dest")"; cp "$tmp" "$dest"; written+=("${dest#"$TARGET/"}")
  fi
done < <(find "$KIT_DIR/template" -type f ! -name '.DS_Store' -print0)
find "$TARGET/.claude" -name '*.sh' -exec chmod +x {} + 2>/dev/null || true
ensure_gitattributes
git -C "$KIT_DIR" rev-parse --short HEAD > "$TARGET/.claude/.harness-version" 2>/dev/null || true

list() { [ "$#" -gt 0 ] && printf '  %s\n' "$@"; return 0; }
if [ "$UPDATE" = "1" ]; then
  echo "Harness updated in $TARGET (kit version $(cat "$TARGET/.claude/.harness-version" 2>/dev/null || echo unknown))."
  [ "${#written[@]}" -gt 0 ] && { echo; echo "New files:"; list "${written[@]}"; }
  [ "${#updated[@]}" -gt 0 ] && { echo; echo "Updated:"; list "${updated[@]}"; }
  [ "$backed_up" = "1" ] && echo && echo "Previous versions saved in ${BACKUP_DIR#"$TARGET/"}/ (add .harness-backup/ to .gitignore)."
  if [ "${#kept[@]}" -gt 0 ]; then
    echo; echo "Your version kept, update written as .harness-new:"; list "${kept[@]}"
    cat <<'EOF'

Next steps:
  1. Restart Claude Code in the project (new commands load at start), then run: /merge-harness-update
     It merges CLAUDE.md.harness-new and AGENTS.md.harness-new into your files, keeping your content.
  2. If .claude/settings.json.harness-new exists, merge it by hand (Claude may not edit settings).
  3. Run .claude/gate.sh and commit.
EOF
  else
    echo; echo "Nothing to merge. Run .claude/gate.sh and commit."
  fi
  exit 0
fi

echo "Installed ${#written[@]} files into $TARGET."
if [ "${#kept[@]}" -gt 0 ]; then
  echo
  echo "These files already existed and were NOT overwritten. Merge the .harness-new copies by hand:"
  list "${kept[@]}"
fi
cat <<EOF

Next steps:
  1. Check .claude/harness.env, then run: .claude/gate.sh
  2. Open Claude Code in the project and run: /fill-claude-md
  3. Fill "Product invariants" in CLAUDE.md yourself: it is the part no tool can guess.
EOF

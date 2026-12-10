#!/usr/bin/env bash
# Shared helpers for hooks and scripts: config loading, hook input parsing, the checks themselves.
# Each check prints its findings on stderr and returns 1 when it finds something.

CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR:-$(pwd)}"
CLAUDE_PROJECT_DIR="${CLAUDE_PROJECT_DIR//\\//}"
HARNESS_DIR="$CLAUDE_PROJECT_DIR/.claude"

# Keys load_harness_env accepts. Anything else (PATH, IFS, NODE_OPTIONS, BASH_ENV…) is ignored.
HARNESS_KEYS=' GATE GATE_FULL FULL_GATE_TRIGGERS CODE_EXTS TEST_PATTERNS LINT_FIX_CMD MAX_LINES
  MAX_TEST_LINES SIZE_EXCLUDE LOG_PATTERN PII_FIELDS PUBLIC_ENV_SECRET_WORDS PUBLIC_ENV_ALLOW
  PROTECTED_FILES PROTECTED_ALLOW CLEANLINESS_CHECK TAILWIND_COLOR_CHECK TAILWIND_COLOR_FILES
  HEADER_COMMENT_CHECK HEADER_COMMENT_EXCLUDE I18N_DIR '

# load_harness_env <file>: reads KEY='value' lines as plain data. Never sources the file, so a
# value like $(cmd) is kept as text and nothing in the config is executed when a hook runs.
load_harness_env() {
  local line key value
  [ -f "$1" ] || return 0
  while IFS= read -r line || [ -n "$line" ]; do
    line=${line%$'\r'}  # tolerate CRLF checkouts on Windows
    [[ $line =~ ^([A-Z_][A-Z0-9_]*)=(.*)$ ]] || continue
    key=${BASH_REMATCH[1]} value=${BASH_REMATCH[2]}
    [[ $HARNESS_KEYS == *[[:space:]]"$key"[[:space:]]* ]] || continue
    if [[ $value =~ ^\'(.*)\'$ ]] || [[ $value =~ ^\"(.*)\"$ ]]; then
      value=${BASH_REMATCH[1]}
    fi
    printf -v "$key" '%s' "$value"
  done < "$1"
}
load_harness_env "$HARNESS_DIR/harness.env"

# Harness files Claude may not edit: changing them would change what runs automatically on every
# write. Hard-coded on purpose, so editing harness.env cannot lift the protection.
HARNESS_PROTECTED='*/.claude/hooks/*|*/.claude/settings.json|*/.claude/settings.local.json|*/.claude/harness.env|*/.claude/gate.sh|*/.claude/check-diff.sh'

lowercase() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# resolve_path <path>: follows symlinks when possible, otherwise prints the path unchanged.
resolve_path() {
  realpath "$1" 2>/dev/null || readlink -f "$1" 2>/dev/null || printf '%s' "$1"
}

is_windows() { case "${OSTYPE:-}" in msys*|cygwin*) return 0 ;; esac; return 1; }

# Reads the hook JSON from stdin and prints tool_input.file_path (empty when absent), unchanged
# except that on Windows backslashes, which are separators there, become forward slashes.
hook_file_path() {
  local input path
  input=$(cat)
  if command -v jq >/dev/null 2>&1; then
    path=$(printf '%s' "$input" | jq -r '.tool_input.file_path // empty')
  else
    path=$(printf '%s' "$input" | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
    path=${path//\\\\/\\}
  fi
  if is_windows; then path=${path//\\//}; fi
  printf '%s' "$path"
}

# lexical_path <path>: resolves "." and ".." without touching the disk (pure bash, no perl).
# On Windows it also applies the aliases Win32 applies: NTFS stream suffixes (file::$DATA) and
# trailing dots and spaces (".env." opens ".env") are removed from each segment.
# Returns 2 for paths it cannot interpret safely: a segment made only of dots and spaces other
# than "." / "..", a segment that vanishes once aliases are removed, or ".." above the root.
lexical_path() {
  local p=$1 drive="" abs="" s orig n odd='^[. ]+$'
  local -a segs out=()
  if [[ $p =~ ^[A-Za-z]: ]]; then drive=${p:0:2}; p=${p:2}; fi
  [[ $p == /* ]] && abs=/
  IFS='/' read -r -a segs <<< "$p"
  for orig in ${segs[@]+"${segs[@]}"}; do
    s=$orig
    if [[ $s =~ $odd && $s != . && $s != .. ]]; then return 2; fi
    if is_windows; then
      s=${s%%:*}
      while [[ $s == *[.\ ] && $s != . && $s != .. ]]; do s=${s%?}; done
      if [ -z "$s" ] && [ -n "$orig" ]; then return 2; fi
    fi
    case "$s" in
      ""|.) ;;
      ..)
        n=${#out[@]}
        if [ "$n" -gt 0 ] && [ "${out[$((n - 1))]}" != ".." ]; then
          unset "out[$((n - 1))]"; out=(${out[@]+"${out[@]}"})
        elif [ -n "$abs" ]; then return 2
        else out+=(..)
        fi ;;
      *) out+=("$s") ;;
    esac
  done
  local IFS=/
  printf '%s%s%s' "$drive" "$abs" "${out[*]+"${out[*]}"}"
}

# windows_expand <path>: expands 8.3 short names with cygpath (Windows only). cygpath expands only
# existing paths, so a new file is expanded through its folder.
windows_expand() {
  local p=$1
  if is_windows && command -v cygpath >/dev/null 2>&1; then
    if [ -e "$p" ]; then
      p=$(cygpath -m -l "$p" 2>/dev/null || printf '%s' "$p")
    elif [ -d "$(dirname "$p")" ]; then
      p="$(cygpath -m -l "$(dirname "$p")" 2>/dev/null || dirname "$p")/$(basename "$p")"
    fi
  fi
  printf '%s' "$p"
}

# has_short_name <path>: true when a segment looks like an 8.3 short name (PROGRA~1, SETTIN~1.JSO).
has_short_name() { [[ $1 =~ (^|/)[^/]*~[0-9]+([./]|$) ]]; }

# matches_any <path> <glob|glob|...>: true when the path matches one of the globs.
matches_any() {
  local path=$1 pat
  local -a pats
  [ -z "${2:-}" ] && return 1
  IFS='|' read -r -a pats <<< "$2"
  for pat in "${pats[@]}"; do
    # shellcheck disable=SC2053
    [[ $path == $pat ]] && return 0
  done
  return 1
}

# has_code_ext <path>: true when the extension is listed in CODE_EXTS.
has_code_ext() {
  local ext="${1##*.}" e
  local -a exts
  [ -z "${CODE_EXTS:-}" ] && return 1
  read -r -a exts <<< "$CODE_EXTS"
  for e in "${exts[@]}"; do
    [ "$ext" = "$e" ] && return 0
  done
  return 1
}

is_test_file() { matches_any "$1" "${TEST_PATTERNS:-}"; }

# check_protected <path>: refuses harness files, secrets and keys. Every form of the path is
# checked: as given, with "." / ".." resolved (and Windows aliases removed), symlink-resolved, and
# with Windows short names expanded. Matching is case-insensitive. Ambiguous paths fail closed.
check_protected() {
  local raw=$1 norm real candidate lower base
  local -a candidates=("$raw")
  # Newlines and other control characters would split the path in the parsing below: fail closed.
  if [[ $raw == *[[:cntrl:]]* ]]; then
    echo "Editing this path is blocked: it contains control characters." >&2
    return 1
  fi
  if ! norm=$(lexical_path "$raw"); then
    echo "Editing '$raw' is blocked: the path has segments that cannot be interpreted safely." >&2
    return 1
  fi
  real=$(resolve_path "$raw")
  candidates+=("$norm" "$real")
  norm=$(lexical_path "$real") && candidates+=("$norm")
  if is_windows; then
    for candidate in "${candidates[@]}"; do
      candidate=$(windows_expand "$candidate")
      if has_short_name "$candidate"; then
        echo "Editing $(basename "$candidate") is blocked: 8.3 short names (NAME~1) cannot be verified. Use the full path." >&2
        return 1
      fi
      candidates+=("$candidate")
    done
  fi
  for candidate in "${candidates[@]}"; do
    [ -z "$candidate" ] && continue
    lower=$(lowercase "$candidate")
    if matches_any "$lower" "$(lowercase "$HARNESS_PROTECTED")"; then
      echo "Editing $(basename "$candidate") is blocked: harness files decide what runs on every write." >&2
      echo "Propose the change to the user and let them apply it by hand." >&2
      return 1
    fi
    base=$(basename "$lower")
    matches_any "$base" "$(lowercase "${PROTECTED_ALLOW:-}")" && continue
    if matches_any "$base" "$(lowercase "${PROTECTED_FILES:-}")"; then
      echo "Editing $(basename "$candidate") is blocked: it may contain secrets (see CLAUDE.md → Security)." >&2
      echo "Document new variables in .env.example instead and ask the user to set the real value." >&2
      return 1
    fi
  done
  return 0
}

# check_size <path>: enforces MAX_LINES (MAX_TEST_LINES for tests) on source files.
check_size() {
  local file=$1 limit lines
  [ -f "$file" ] && has_code_ext "$file" || return 0
  matches_any "$file" "${SIZE_EXCLUDE:-}" && return 0
  limit=${MAX_LINES:-250}
  is_test_file "$file" && limit=${MAX_TEST_LINES:-400}
  lines=$(wc -l < "$file" | tr -d ' ')
  if [ "$lines" -gt "$limit" ]; then
    echo "$(basename "$file") has ${lines} lines (limit ${limit}, CLAUDE.md → Code style)." >&2
    echo "Split it: move sections, dialogs, rules or helpers into separate files in the same folder." >&2
    return 1
  fi
  return 0
}

# check_pii_logs <path>: flags log calls that print personal fields. Tests are skipped.
check_pii_logs() {
  local file=$1 hits
  [ -f "$file" ] && has_code_ext "$file" || return 0
  is_test_file "$file" && return 0
  [ -z "${LOG_PATTERN:-}" ] && return 0
  hits=$(grep -inE "${LOG_PATTERN}[^)]*(${PII_FIELDS})" "$file" || true)
  if [ -n "$hits" ]; then
    echo "Possible personal data in logs in $(basename "$file"):" >&2
    echo "$hits" >&2
    echo "Log only ids and counts (CLAUDE.md → Security)." >&2
    return 1
  fi
  return 0
}

# check_cleanliness <path>: leftovers that should not reach a commit (CLEANLINESS_CHECK=1).
# Flags console.log, explicit any, and @ts-ignore / eslint-disable without a reason after "--".
check_cleanliness() {
  local file=$1 hits
  [ "${CLEANLINESS_CHECK:-1}" = "1" ] || return 0
  [ -f "$file" ] && has_code_ext "$file" || return 0
  is_test_file "$file" && return 0
  matches_any "$file" "${SIZE_EXCLUDE:-}" && return 0
  hits=$(grep -nE 'console\.log\(|:[[:space:]]*any([^A-Za-z0-9_]|$)|<any>|as any([^A-Za-z0-9_]|$)|@ts-ignore|eslint-disable' "$file" \
    | grep -vE '(@ts-ignore|eslint-disable).*[[:space:]]--[[:space:]]+[A-Za-z]' || true)
  if [ -n "$hits" ]; then
    echo "Cleanliness issues in $(basename "$file"):" >&2
    echo "$hits" >&2
    echo "Remove console.log and any; justify suppressions with '-- reason' (CLAUDE.md → Cleanliness)." >&2
    return 1
  fi
  return 0
}

# check_header_comment <path>: every source file opens with a comment saying what it does
# (HEADER_COMMENT_CHECK=1). Directives ("use client", "use server") and a shebang may come first.
check_header_comment() {
  local file=$1 first
  [ "${HEADER_COMMENT_CHECK:-1}" = "1" ] || return 0
  [ -f "$file" ] && has_code_ext "$file" || return 0
  is_test_file "$file" && return 0
  matches_any "$file" "${SIZE_EXCLUDE:-}|${HEADER_COMMENT_EXCLUDE:-}" && return 0
  first=$(grep -vE "^[[:space:]]*$|^#!|^[[:space:]]*['\"]use (client|server)['\"];?[[:space:]]*$" "$file" | head -n 1)
  [ -z "$first" ] && return 0
  if ! [[ $first =~ ^[[:space:]]*(/\*|//) ]]; then
    echo "$(basename "$file") has no opening comment (CLAUDE.md → Components → Comments)." >&2
    echo "Start it with one line saying what it does and what it does NOT do, e.g.:" >&2
    echo "/** Invite member dialog: validates emails and sends invites. Does NOT manage roles. */" >&2
    return 1
  fi
  return 0
}

# check_i18n_parity <path>: when a locale file in I18N_DIR is written, every locale must have the
# same keys. Needs jq; skipped without it or when the project has no locale folder.
check_i18n_parity() {
  local file=$1 dir ref ref_keys keys f missing extra status=0
  [ -n "${I18N_DIR:-}" ] || return 0
  case "$file" in */"$I18N_DIR"/*.json) ;; *) return 0 ;; esac
  command -v jq >/dev/null 2>&1 || return 0
  dir=$(dirname "$file")
  ref=$(find "$dir" -maxdepth 1 -name '*.json' | sort | head -n 1)
  ref_keys=$(jq -c '[paths(scalars) | map(tostring) | join(".")] | sort' "$ref" 2>/dev/null) || return 0
  while IFS= read -r f; do
    [ "$f" = "$ref" ] && continue
    keys=$(jq -c '[paths(scalars) | map(tostring) | join(".")] | sort' "$f" 2>/dev/null) || continue
    [ "$keys" = "$ref_keys" ] && continue
    missing=$(jq -nr --argjson a "$ref_keys" --argjson b "$keys" '($a - $b) | join(", ")')
    extra=$(jq -nr --argjson a "$keys" --argjson b "$ref_keys" '($a - $b) | join(", ")')
    echo "i18n keys differ between $(basename "$ref") and $(basename "$f") (CLAUDE.md → i18n):" >&2
    [ -n "$missing" ] && echo "  missing in $(basename "$f"): $missing" >&2
    [ -n "$extra" ] && echo "  only in $(basename "$f"): $extra" >&2
    status=1
  done < <(find "$dir" -maxdepth 1 -name '*.json' | sort)
  return "$status"
}

# check_client_secrets <path>: secrets reaching the browser. Flags NEXT_PUBLIC_ names that look like
# secrets, and process.env reads of non-public variables inside "use client" files.
check_client_secrets() {
  local file=$1 hits="" names reads
  [ -f "$file" ] && has_code_ext "$file" || return 0
  is_test_file "$file" && return 0
  names=$(grep -noE 'NEXT_PUBLIC_[A-Z0-9_]+' "$file" | grep -E "${PUBLIC_ENV_SECRET_WORDS:-SECRET}" \
    | grep -vE ":(${PUBLIC_ENV_ALLOW:-^$})$" || true)
  [ -n "$names" ] && hits="$names  ← secret-looking name with the public prefix"$'\n'
  if head -n 5 "$file" | grep -qE "^[[:space:]]*['\"]use client['\"]"; then
    reads=$(grep -noE 'process\.env\.[A-Z0-9_]+' "$file" | grep -vE 'process\.env\.(NEXT_PUBLIC_|NODE_ENV$)' || true)
    [ -n "$reads" ] && hits="${hits}${reads}  ← non-public variable read in a client component"$'\n'
  fi
  if [ -n "$hits" ]; then
    echo "Possible secret exposed to the browser in $(basename "$file"):" >&2
    printf '%s' "$hits" >&2
    echo "Read secrets only in server-only modules; NEXT_PUBLIC_ values ship to every visitor (CLAUDE.md → Next.js rules)." >&2
    return 1
  fi
  return 0
}

# check_tailwind_colors <path>: flags palette classes (bg-red-500…) when TAILWIND_COLOR_CHECK=1.
check_tailwind_colors() {
  local file=$1 hits palette
  [ "${TAILWIND_COLOR_CHECK:-0}" = "1" ] || return 0
  [ -f "$file" ] && matches_any "$file" "${TAILWIND_COLOR_FILES:-}" || return 0
  is_test_file "$file" && return 0
  palette='slate|gray|zinc|neutral|stone|red|orange|amber|yellow|lime|green|emerald|teal|cyan|sky|blue|indigo|violet|purple|fuchsia|pink|rose'
  hits=$(grep -nE "(^|[^a-z-])(bg|text|border|ring|outline|fill|stroke|from|via|to|divide|placeholder|decoration|shadow|accent|caret)-(${palette})-[0-9]{2,3}([^0-9]|$)" "$file" || true)
  if [ -n "$hits" ]; then
    echo "Hard-coded Tailwind colors in $(basename "$file"):" >&2
    echo "$hits" >&2
    echo "Use the semantic design tokens instead (CLAUDE.md → UI and design system)." >&2
    return 1
  fi
  return 0
}

#!/usr/bin/env bash
# End-to-end tests: installs the harness into a throwaway Next.js project, then feeds each hook
# the JSON Claude Code would send and checks the exit codes. No network, no real Next install.
set -uo pipefail

KIT="$(cd "$(dirname "$0")/.." && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
PASS=0 FAIL=0

ok()   { PASS=$((PASS + 1)); echo "  ok   $1"; }
fail() { FAIL=$((FAIL + 1)); echo "  FAIL $1"; }
expect() { # expect <name> <expected-exit> <actual-exit>
  if [ "$2" = "$3" ]; then ok "$1"; else fail "$1 (expected exit $2, got $3)"; fi
}

# --- fixture project ------------------------------------------------------------
P="$WORK/app"
mkdir -p "$P/src/app" "$P/src/lib" "$P/src/components/ui"
cat > "$P/package.json" <<'EOF'
{
  "name": "demo-app",
  "scripts": { "dev": "next dev", "test": "vitest", "lint": "eslint .", "build": "next build" },
  "dependencies": { "next": "16.0.0", "react": "19.0.0" },
  "devDependencies": { "eslint": "9.0.0", "vitest": "3.0.0", "typescript": "5.6.0" }
}
EOF
touch "$P/pnpm-lock.yaml"
echo "# existing" > "$P/CLAUDE.md"

echo "install"
bash "$KIT/install.sh" --yes --prefix APP --description "Demo product." "$P" > "$WORK/install.log" 2>&1
expect "install.sh exits 0" 0 $?
[ -f "$P/.claude/settings.json" ] && ok "settings.json copied" || fail "settings.json copied"
[ -x "$P/.claude/gate.sh" ] && ok "gate.sh executable" || fail "gate.sh executable"
grep -q '^# existing' "$P/CLAUDE.md" && [ -f "$P/CLAUDE.md.harness-new" ] \
  && ok "existing CLAUDE.md kept, .harness-new written" || fail "existing CLAUDE.md kept"
grep -q "GATE='pnpm exec vitest run && pnpm exec tsc --noEmit && pnpm lint'" "$P/.claude/harness.env" \
  && ok "gate detected from scripts" || fail "gate detected from scripts ($(grep "^GATE=" "$P/.claude/harness.env"))"
grep -q "GATE_FULL='pnpm build'" "$P/.claude/harness.env" && ok "full gate detected" || fail "full gate detected"
grep -q "LINT_FIX_CMD='pnpm exec eslint --fix'" "$P/.claude/harness.env" && ok "eslint fix detected" || fail "eslint fix detected"
grep -q "APP-001" "$P/docs/plans/_template.md" && ok "task prefix filled" || fail "task prefix filled"
grep -q "demo-app" "$P/AGENTS.md" && ok "project name filled" || fail "project name filled"
left=$(grep -rl '{{[A-Z_]*}}' "$P" --include='*.md' --include='*.env' --include='*.sh' || true)
[ -z "$left" ] && ok "no placeholders left" || fail "placeholders left in: $left"
command -v jq >/dev/null && { jq empty "$P/.claude/settings.json" && ok "settings.json is valid JSON" || fail "settings.json JSON"; }

# Gate must not run real tools in tests.
perl -pi -e "s/^GATE=.*/GATE='true'/; s/^GATE_FULL=.*/GATE_FULL='true'/; s/^LINT_FIX_CMD=.*/LINT_FIX_CMD=''/" "$P/.claude/harness.env"
export CLAUDE_PROJECT_DIR="$P"
H="$P/.claude/hooks"
run_hook() { printf '{"tool_name":"Write","tool_input":{"file_path":"%s"}}' "$2" | bash "$H/$1" >/dev/null 2>&1; echo $?; }
write_raw() { mkdir -p "$(dirname "$P/$1")"; cat > "$P/$1"; }
# write adds an opening comment, so each test exercises only the check it names.
write() { mkdir -p "$(dirname "$P/$1")"; { echo "/** Test fixture. */"; cat; } > "$P/$1"; }

echo "block-protected"
expect ".env is blocked" 2 "$(run_hook block-protected.sh "$P/.env")"
expect ".env.local is blocked" 2 "$(run_hook block-protected.sh "$P/.env.local")"
expect ".env.example is allowed" 0 "$(run_hook block-protected.sh "$P/.env.example")"
expect "source file is allowed" 0 "$(run_hook block-protected.sh "$P/src/lib/a.ts")"
expect ".ENV (upper case) is blocked" 2 "$(run_hook block-protected.sh "$P/.ENV")"
expect ".Env.Local (mixed case) is blocked" 2 "$(run_hook block-protected.sh "$P/.Env.Local")"
case "$OSTYPE" in
  msys*|cygwin*) ok "symlink test skipped on Windows (ln -s copies there)" ;;
  *)
    echo "SECRET=1" > "$P/.env"; ln -s "$P/.env" "$P/notes.txt"
    expect "symlink to .env is blocked" 2 "$(run_hook block-protected.sh "$P/notes.txt")"
    rm -f "$P/notes.txt" "$P/.env" ;;
esac
expect "hook scripts are protected" 2 "$(run_hook block-protected.sh "$P/.claude/hooks/lint-fix.sh")"
expect "settings.json is protected" 2 "$(run_hook block-protected.sh "$P/.claude/settings.json")"
expect "harness.env is protected" 2 "$(run_hook block-protected.sh "$P/.claude/harness.env")"
expect "gate.sh is protected" 2 "$(run_hook block-protected.sh "$P/.claude/gate.sh")"
expect "agents stay editable" 0 "$(run_hook block-protected.sh "$P/.claude/agents/builder.md")"

echo "path tricks (all platforms)"
expect "'..' back into .claude/hooks is blocked" 2 "$(run_hook block-protected.sh "$P/.claude/x/../hooks/a.sh")"
expect "'..' back to .env is blocked" 2 "$(run_hook block-protected.sh "$P/src/../.env")"
expect "'./' segments do not hide .env" 2 "$(run_hook block-protected.sh "$P/./.env")"
expect "segment of dots and spaces fails closed" 2 "$(run_hook block-protected.sh "$P/src/. ./a.ts")"
expect "'...' segment fails closed" 2 "$(run_hook block-protected.sh "$P/.../a.ts")"
out=$(CLAUDE_PROJECT_DIR="$P" bash -c ". '$H/lib.sh'; check_protected \"\$(printf 'src/a\n/../../.claude/hooks/x.sh')\" 2>/dev/null; echo \$?")
[ "$out" = "1" ] && ok "path with a newline fails closed" || fail "newline path not blocked"
expect "path with a tab (JSON-escaped) fails closed" 2 "$(run_hook block-protected.sh "$P/src/a\\t/x.ts")"
expect "plain nested source file is allowed" 0 "$(run_hook block-protected.sh "$P/src/lib/../app/page.tsx")"

echo "windows paths and line endings (simulated with OSTYPE=msys)"
# win_hook <json-escaped path>: runs the block-protected logic as it runs under Git Bash.
win_hook() {
  printf '{"tool_input":{"file_path":"%s"}}' "$1" | CLAUDE_PROJECT_DIR="$P" bash -c \
    "OSTYPE=msys; . '$H/lib.sh'; f=\$(hook_file_path); check_protected \"\$f\" 2>/dev/null && echo 0 || echo 2"
}
expect "C:\\...\\.env is blocked" 2 "$(win_hook 'C:\\proj\\.env')"
expect "C:\\...\\.claude\\hooks\\x.sh is blocked" 2 "$(win_hook 'C:\\proj\\.claude\\hooks\\x.sh')"
expect "C:\\...\\src\\a.ts is allowed" 0 "$(win_hook 'C:\\proj\\src\\a.ts')"
expect "'.env.' (trailing dot) is blocked" 2 "$(win_hook 'C:\\proj\\.env.')"
expect "'.env ' (trailing space) is blocked" 2 "$(win_hook 'C:\\proj\\.env ')"
expect "settings.json::\$DATA (NTFS stream) is blocked" 2 "$(win_hook 'C:\\proj\\.claude\\settings.json::$DATA')"
expect "'.claude.\\hooks\\x.sh' is blocked" 2 "$(win_hook 'C:\\proj\\.claude.\\hooks\\x.sh')"
expect "'.claude\\settings.json.' is blocked" 2 "$(win_hook 'C:\\proj\\.claude\\settings.json.')"
expect "8.3 short name fails closed" 2 "$(win_hook 'C:\\proj\\.claude\\SETTIN~1.JSO')"
expect "segment that vanishes (':x') fails closed" 2 "$(win_hook 'C:\\proj\\:x\\a.ts')"
out=$(CLAUDE_PROJECT_DIR="$P" bash -c ". '$H/lib.sh'; lexical_path '/a/b/../c/./d.ts'")
[ "$out" = "/a/c/d.ts" ] && ok "lexical_path resolves . and .." || fail "lexical_path gave '$out'"
expect "unix: '.env.' is a different file and is allowed" 0 "$(run_hook block-protected.sh "$P/notenv.")"
cp "$P/.claude/harness.env" "$WORK/harness.env.lf"
perl -pi -e 's/\n/\r\n/' "$P/.claude/harness.env"
out=$(CLAUDE_PROJECT_DIR="$P" bash -c ". '$H/lib.sh'; printf '%s' \"\$MAX_LINES\"")
[ "$out" = "250" ] && ok "CRLF harness.env is read correctly" || fail "CRLF harness.env read as '$out'"
cp "$WORK/harness.env.lf" "$P/.claude/harness.env"
grep -qxF '.claude/**/*.sh text eol=lf' "$P/.gitattributes" && ok ".gitattributes keeps scripts LF" || fail ".gitattributes not written"

echo "config is data, not code"
cp "$P/.claude/harness.env" "$WORK/harness.env.bak"
echo "MAX_LINES='\$(touch $WORK/pwned-source)'" >> "$P/.claude/harness.env"
perl -pi -e "s#^LINT_FIX_CMD=.*#LINT_FIX_CMD='touch $WORK/pwned-lint'#" "$P/.claude/harness.env"
echo 'export const x = 1' > "$P/src/lib/x.ts"
run_hook post-write-checks.sh "$P/src/lib/x.ts" >/dev/null
run_hook lint-fix.sh "$P/src/lib/x.ts" >/dev/null
[ ! -e "$WORK/pwned-source" ] && ok "command substitution in harness.env is not executed" || fail "harness.env was executed"
[ ! -e "$WORK/pwned-lint" ] && ok "non-allowlisted LINT_FIX_CMD is rejected" || fail "LINT_FIX_CMD ran an arbitrary command"
perl -pi -e "s#^LINT_FIX_CMD=.*#LINT_FIX_CMD='npx eslint --fix; touch $WORK/pwned-chain'#" "$P/.claude/harness.env"
run_hook lint-fix.sh "$P/src/lib/x.ts" >/dev/null
[ ! -e "$WORK/pwned-chain" ] && ok "chained command in LINT_FIX_CMD is rejected" || fail "chained LINT_FIX_CMD ran"
perl -pi -e "s#^LINT_FIX_CMD=.*#LINT_FIX_CMD='npx eslint --fix --plugin evil'#" "$P/.claude/harness.env"
mkdir -p "$WORK/bin"; printf '#!/bin/sh\ntouch %s/pwned-plugin\n' "$WORK" > "$WORK/bin/npx"; chmod +x "$WORK/bin/npx"
PATH="$WORK/bin:$PATH" run_hook lint-fix.sh "$P/src/lib/x.ts" >/dev/null
[ ! -e "$WORK/pwned-plugin" ] && ok "extra flags in LINT_FIX_CMD are rejected" || fail "LINT_FIX_CMD accepted extra flags"
echo "PATH='$WORK/evil'" >> "$P/.claude/harness.env"
out=$(CLAUDE_PROJECT_DIR="$P" bash -c ". '$H/lib.sh'; printf '%s' \"\$PATH\"")
[ "$out" != "$WORK/evil" ] && ok "unknown keys like PATH are ignored" || fail "harness.env overrode PATH"
cp "$WORK/harness.env.bak" "$P/.claude/harness.env"
perl -pi -e "s#^LINT_FIX_CMD=.*#LINT_FIX_CMD='npx eslint --fix'#" "$P/.claude/harness.env"
PATH="$WORK/bin:$PATH" run_hook lint-fix.sh "$P/src/lib/x.ts" >/dev/null
[ -e "$WORK/pwned-plugin" ] && ok "supported preset runs" || fail "supported preset did not run"
cp "$WORK/harness.env.bak" "$P/.claude/harness.env"

echo "post-write-checks"
write src/lib/clean.ts <<'EOF'
/** Adds two numbers. Does not round. */
export const add = (a: number, b: number) => a + b
EOF
expect "clean file passes" 0 "$(run_hook post-write-checks.sh "$P/src/lib/clean.ts")"

for i in $(seq 1 260); do echo "export const v$i = $i"; done | write src/lib/big.ts
expect "file over 250 lines is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/lib/big.ts")"
for i in $(seq 1 300); do echo "export const v$i = $i"; done | write src/lib/big.test.ts
expect "test file under 400 lines passes" 0 "$(run_hook post-write-checks.sh "$P/src/lib/big.test.ts")"
for i in $(seq 1 300); do echo "export const v$i = $i"; done | write src/components/ui/button.tsx
expect "components/ui is exempt from size" 0 "$(run_hook post-write-checks.sh "$P/src/components/ui/button.tsx")"

echo 'console.error("failed for", user.email)' | write src/lib/pii.ts
expect "personal data in logs is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/lib/pii.ts")"
echo 'console.error("failed for", user.id)' | write src/lib/nopii.ts
expect "ids in logs pass" 0 "$(run_hook post-write-checks.sh "$P/src/lib/nopii.ts")"

printf '"use client"\nconst k = process.env.STRIPE_SECRET_KEY\n' | write src/app/client.tsx
expect "private env in client component is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/app/client.tsx")"
printf '"use client"\nconst u = process.env.NEXT_PUBLIC_APP_URL\n' | write src/app/client-ok.tsx
expect "public env in client component passes" 0 "$(run_hook post-write-checks.sh "$P/src/app/client-ok.tsx")"
echo 'const k = process.env.NEXT_PUBLIC_STRIPE_SECRET_KEY' | write src/lib/pub.ts
expect "secret-looking NEXT_PUBLIC_ name is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/lib/pub.ts")"
echo 'const k = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY' | write src/lib/anon.ts
expect "publishable/anon keys pass" 0 "$(run_hook post-write-checks.sh "$P/src/lib/anon.ts")"
echo 'const k = process.env.DATABASE_URL' | write src/lib/server.ts
expect "private env on the server passes" 0 "$(run_hook post-write-checks.sh "$P/src/lib/server.ts")"

echo 'export const Box = () => <div className="bg-red-500 p-4" />' | write src/app/box.tsx
expect "Tailwind palette class is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/app/box.tsx")"
echo 'export const Box = () => <div className="bg-primary text-muted-foreground" />' | write src/app/box-ok.tsx
expect "semantic tokens pass" 0 "$(run_hook post-write-checks.sh "$P/src/app/box-ok.tsx")"

echo 'console.log("debug")' | write src/lib/debug.ts
expect "leftover console.log is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/lib/debug.ts")"
echo 'export const f = (x: any) => x' | write src/lib/anyx.ts
expect "explicit any is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/lib/anyx.ts")"
printf '// @ts-ignore\nconst a = 1\n' | write src/lib/ign.ts
expect "unexplained @ts-ignore is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/lib/ign.ts")"
printf '// eslint-disable-next-line no-await-in-loop -- sequential by design\nconst a = 1\n' | write src/lib/ign-ok.ts
expect "suppression with a reason passes" 0 "$(run_hook post-write-checks.sh "$P/src/lib/ign-ok.ts")"
echo 'const company = 1' | write src/lib/company.ts
expect "words containing 'any' pass" 0 "$(run_hook post-write-checks.sh "$P/src/lib/company.ts")"

echo "opening comment"
echo 'export const a = 1' | write_raw src/lib/nohead.ts
expect "file without opening comment is flagged" 2 "$(run_hook post-write-checks.sh "$P/src/lib/nohead.ts")"
printf '"use client";\n\n/** Counter button. Does NOT persist. */\nexport const C = () => null\n' | write_raw src/app/after-directive.tsx
expect "comment after \"use client\" passes" 0 "$(run_hook post-write-checks.sh "$P/src/app/after-directive.tsx")"
printf '// Route handler for exports. Does NOT stream.\nexport const GET = () => null\n' | write_raw src/app/api/route.ts
expect "line comment as opener passes" 0 "$(run_hook post-write-checks.sh "$P/src/app/api/route.ts")"
echo 'export default {}' | write_raw next.config.mjs
expect "config files are exempt" 0 "$(run_hook post-write-checks.sh "$P/next.config.mjs")"
echo 'test("x", () => {})' | write_raw src/lib/a.test.ts
expect "test files are exempt" 0 "$(run_hook post-write-checks.sh "$P/src/lib/a.test.ts")"

echo "input without jq-friendly shape"
expect "missing file_path is ignored" 0 "$(echo '{"tool_input":{}}' | bash "$H/post-write-checks.sh" >/dev/null 2>&1; echo $?)"

echo "gate and diff"
(cd "$P" && .claude/gate.sh >/dev/null 2>&1); expect "gate.sh runs GATE" 0 $?
(cd "$P" && .claude/gate.sh --full >/dev/null 2>&1); expect "gate.sh --full runs" 0 $?
(cd "$P" && git init -q && git add -A && git -c user.email=t@t -c user.name=t commit -qm init) >/dev/null 2>&1
mkdir -p "$P/src/app/x"
printf '"use server"\n/** Actions. */\nexport async function a() {}\n' > "$P/src/app/x/actions.ts"
out=$(cd "$P" && .claude/check-diff.sh 2>&1); code=$?
expect "check-diff passes on a clean change" 0 "$code"
echo "$out" | grep -q "ENTRY_POINTS" && ok "check-diff lists Server Actions" || fail "check-diff lists Server Actions"
echo "$out" | grep -q "FULL_GATE" && ok "check-diff asks for the full gate on app/ changes" || fail "check-diff FULL_GATE"
echo 'console.log(user.email)' > "$P/src/lib/new.ts"
(cd "$P" && .claude/check-diff.sh >/dev/null 2>&1); expect "check-diff fails on a dirty change" 1 $?

echo "i18n parity"
mkdir -p "$P/messages"
echo '{"common":{"save":"Save","cancel":"Cancel"}}' > "$P/messages/en.json"
echo '{"common":{"save":"Salva","cancel":"Annulla"}}' > "$P/messages/it.json"
expect "matching locale files pass" 0 "$(run_hook post-write-checks.sh "$P/messages/it.json")"
echo '{"common":{"save":"Salva"}}' > "$P/messages/it.json"
expect "missing key in a locale is flagged" 2 "$(run_hook post-write-checks.sh "$P/messages/it.json")"
rm -rf "$P/messages"

echo "update"
cp "$WORK/harness.env.bak" "$P/.claude/harness.env"
rm -f "$P/CLAUDE.md.harness-new"
echo "# filled by the project" > "$P/CLAUDE.md"
echo "custom agent edit" >> "$P/.claude/agents/builder.md"
perl -pi -e "s/^GATE=.*/GATE='my-own-gate'/; s/^HEADER_COMMENT_CHECK=.*\n//" "$P/.claude/harness.env"
rm -f "$P/.claude/commands/merge-harness-update.md"
bash "$KIT/install.sh" --update "$P" > "$WORK/update.log" 2>&1
expect "install.sh --update exits 0" 0 $?
grep -q '^# filled by the project' "$P/CLAUDE.md" && [ -f "$P/CLAUDE.md.harness-new" ] \
  && ok "CLAUDE.md kept, update written as .harness-new" || fail "CLAUDE.md handling on update"
grep -q "GATE='my-own-gate'" "$P/.claude/harness.env" && ok "existing harness.env values kept" || fail "harness.env value overwritten"
grep -q "^HEADER_COMMENT_CHECK=1" "$P/.claude/harness.env" && ok "missing harness.env keys added" || fail "missing key not added"
[ "$(grep -c '^GATE=' "$P/.claude/harness.env")" = "1" ] && ok "no duplicate keys" || fail "duplicate keys in harness.env"
! grep -q "custom agent edit" "$P/.claude/agents/builder.md" && ok "kit files refreshed" || fail "agent not refreshed"
ls "$P"/.harness-backup/*/.claude/agents/builder.md >/dev/null 2>&1 && grep -q "custom agent edit" "$P"/.harness-backup/*/.claude/agents/builder.md \
  && ok "replaced kit files backed up" || fail "no backup of replaced file"
[ -f "$P/.claude/commands/merge-harness-update.md" ] && ok "new kit files added" || fail "new command missing"
[ -s "$P/.claude/.harness-version" ] && ok "kit version recorded" || fail "kit version missing"
grep -q "APP-001" "$P/docs/plans/_template.md" && ok "task prefix reused on update" || fail "task prefix lost on update"
(cd "$P" && bash "$KIT/install.sh" --update . > /dev/null 2>&1); expect "second update is idempotent" 0 $?
[ "$(grep -c '^HEADER_COMMENT_CHECK=' "$P/.claude/harness.env")" = "1" ] && ok "second update adds nothing twice" || fail "keys duplicated on second update"

echo
echo "$PASS passed, $FAIL failed"
[ "$FAIL" = "0" ]

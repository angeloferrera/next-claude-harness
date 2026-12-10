# next-claude-harness

A ready-to-install harness for building **Next.js** apps with **Claude Code**: a project contract
(`CLAUDE.md`), a team of specialized sub-agents, a plan → build → review workflow, and hooks that
enforce the rules on every file Claude writes.

It is opinionated for the modern Next.js stack: **App Router · React · TypeScript strict ·
Tailwind CSS · Zod · Vitest**. It works with pnpm, npm, yarn and bun.

## Getting started

> **On Windows?** Install Git for Windows first and run every command below in **Git Bash**.
> Details in [Windows](#windows).

### 1. Get the kit (once)

```bash
git clone https://github.com/angeloferrera/next-claude-harness ~/next-claude-harness
```

### 2. Install it into a Next.js project

```bash
cd path/to/your-next-app
~/next-claude-harness/install.sh .
```

The installer asks for a project name, a one-sentence description and a task prefix (e.g. `APP`
→ `APP-001`); add `--yes` to accept the defaults. It reads `package.json` to detect the package
manager and builds the gate from your `test`, `typecheck` and `lint` scripts (plus `build` for the
full gate). Run `install.sh --help` for all options.

### 3. Check the gate

```bash
.claude/gate.sh
```

If a command is missing or wrong, edit `GATE` / `GATE_FULL` in `.claude/harness.env`. No `test`
script yet? Add Vitest first: the harness assumes TDD.

### 4. Tailor the contract

Open Claude Code **inside the project**. If a session was already open there, restart it so the new
commands are loaded. Then run:

```
/fill-claude-md
```

Claude explores the codebase and fills the TODO sections of `CLAUDE.md` (stack, routes, layers,
reference examples, tech debt). It cannot edit `.claude/harness.env` (a hook protects it), so it
lists any changes there for you to apply by hand.

### 5. Write the product invariants yourself

The **Product invariants** section of `CLAUDE.md` is the part no tool can guess: the rules that
make your product what it is (who may see what, what an LLM may never decide, what is immutable).
Write them as facts, with the reason.

### 6. Commit the harness

```bash
git add CLAUDE.md AGENTS.md .claude docs
git commit -m "chore: add Claude Code harness"
```

Everyone on the team now gets the same contract, agents and hooks.

### Already have a CLAUDE.md or .claude/settings.json?

The installer **never overwrites**. Existing files stay untouched and the harness version is written
next to them as `<file>.harness-new` (e.g. `CLAUDE.md.harness-new`). Merge by hand, or ask Claude
to merge them, then delete the `.harness-new` files. For `settings.json`, keep your existing keys
and add the harness `hooks` block. `--force` overwrites instead: use it only on a clean git tree.

### Daily use

| You want to… | Do this |
|---|---|
| Build a feature | `/new-feature <description>` → review the plan in `docs/plans/` → `/build-feature <slug>` |
| Make a small change | Just ask Claude: the contract and hooks apply all the same |
| Check before a commit or PR | `/pr-check` |
| Write a changelog entry | `/make-changelog [PR or branch]` |
| Add translated text | `/i18n-add` (adds the key to every locale file) |
| Run the gate yourself | `.claude/gate.sh` (`--full` adds the production build) |
| Describe a new area of the product | Copy `docs/specs/_template.md` to `docs/specs/<area>.md` |

### Updating a project that already has the harness

```bash
cd ~/next-claude-harness && git pull                              # 1. get the new kit
cd path/to/your-next-app && ~/next-claude-harness/install.sh --update .   # 2. update the project
```

`--update` treats each kind of file differently, so nothing you wrote is lost:

| File | What happens |
|---|---|
| Hooks, scripts, agents, commands, skills, doc templates | Replaced by the new version; the old one is saved in `.harness-backup/<date>/` |
| `.claude/harness.env` | Your values are kept; only new keys are added at the end |
| `CLAUDE.md`, `AGENTS.md` | Kept; the new version is written as `CLAUDE.md.harness-new` / `AGENTS.md.harness-new` |
| `.claude/settings.json` | Kept if you changed it; the new version goes to `settings.json.harness-new` |
| Files new in the kit | Added |

Then:

3. **Restart Claude Code** in the project (new commands load at start) and run
   `/merge-harness-update`. Claude merges the new rules into your `CLAUDE.md` and `AGENTS.md`,
   keeps everything project-specific, and deletes the `.harness-new` files.
4. If `settings.json.harness-new` exists, merge it by hand (Claude may not edit settings).
5. Run `.claude/gate.sh`, review the diff, commit. Add `.harness-backup/` to `.gitignore`.

The installed kit version is recorded in `.claude/.harness-version`.

**Installed before `--update` existed?** Same steps: `--update` works on any earlier install.

---

## Why

Claude Code is only as consistent as the context you give it. Most `CLAUDE.md` files are either
a wall of generic advice ("write clean code") or a 1,000-line dump nobody, model included, reads
end to end. This harness follows a few principles that hold up on real projects:

1. **A contract, not a wishlist.** Rules are concrete and checkable ("functions under 50 lines",
   "every Server Action parses input with Zod"). Non-negotiable rules are marked **(BLOCKING)**.
2. **Hooks enforce what the contract says.** File size, secrets, personal data in logs, client-side
   leaks, leftovers and hard-coded colors are checked on every write, and the hook tells Claude
   exactly how to fix the problem.
3. **One definition of done.** The gate lives in one place (`.claude/harness.env`) and everything
   (CLAUDE.md, agents, commands, pr-check) calls `.claude/gate.sh`.
4. **Plan, build, review: with roles.** A builder implements, independent reviewers check
   architecture, security, UX and performance in parallel, the orchestrator fixes and re-verifies.
5. **Declared up front, detailed where it matters.** Components, comments, skeletons, empty states,
   forms, typography and layouts are spelled out with rules, examples and anti-patterns, so Claude
   does not improvise them. Area specs, plans and deep docs are linked from a documentation index
   with "when to read it".
6. **Honest reports.** Every agent ends with what is done, what is deferred, and what is not verified.

## What gets installed

```
CLAUDE.md                     the project contract (imports AGENTS.md)
AGENTS.md                     short brief for any coding agent
.claude/
  settings.json               hook registration
  harness.env                 every project-specific value: gate, limits, patterns
  gate.sh                     runs the gate (--full adds the production build)
  check-diff.sh               runs all checks on the current diff
  hooks/
    lib.sh                    shared checks
    block-protected.sh        PreToolUse: refuses edits to .env*, keys, certificates
    lint-fix.sh               PostToolUse: eslint --fix (or biome) on the written file
    post-write-checks.sh      PostToolUse: size, opening comment, PII in logs, client secrets,
                              leftovers, colors
  agents/
    builder.md                implements one plan task with TDD
    simplifier.md             splits big files, extracts duplication, removes dead code
    architect-reviewer.md     layers, Server/Client boundary, contracts, cleanliness, tests
    security-reviewer.md      auth on actions/handlers, IDOR, secrets, PII, injection, abuse
    ux-reviewer.md            design system, states, a11y, typography, text length, copy
    performance-reviewer.md   waterfalls, N+1, bundle, rendering, Core Web Vitals
  commands/
    new-feature.md            /new-feature: writes docs/plans/<slug>.md, no code
    build-feature.md          /build-feature: builder → simplify → reviewers → fix → gate
    fill-claude-md.md         /fill-claude-md: tailors CLAUDE.md to your codebase
    make-changelog.md         /make-changelog: user-facing entry in CHANGELOG.md
    merge-harness-update.md   /merge-harness-update: merges a kit update into CLAUDE.md/AGENTS.md
  skills/
    pr-check/SKILL.md         go/no-go checklist before a commit or PR
    i18n-add/SKILL.md         adds translation keys to every locale file
docs/
  specs/_template.md          what an area does (rules, permissions, states, copy)
  plans/_template.md          how a feature is built (decisions, task board)
```

The installer **never overwrites** your files: if `CLAUDE.md` or `.claude/settings.json` already
exist, it writes `CLAUDE.md.harness-new` next to them for you to merge.

## What `CLAUDE.md` covers

| Section | Contents |
|---|---|
| Sources | Which document wins when two disagree |
| Commands and gate | Detected from `package.json`; the gate is blocking |
| Stack | Fixed Next.js stack + "read the installed version's docs, not your memory" |
| Architecture | Route tree, `src/lib/<domain>` layering, dependency rules, reference examples |
| Next.js rules | Server Components by default, Server Actions as public endpoints, `server-only`, `NEXT_PUBLIC_`, `loading`/`error`/`not-found`, caching, images and fonts |
| Product invariants | The rules only you know: fill them in (BLOCKING) |
| Providers and feature flags | Provider tree, fail-closed hooks, flags instead of "coming soon" |
| Security | Auth everywhere, Zod `safeParse`, secrets, logs, uniform 404, abuse, production actions (BLOCKING) |
| Sessions and cookies | Tokens never in JS/URLs/storage, cookie attributes, one cookie module, 401 handling, one-time tokens, passwords |
| CSRF and Route Handlers | Origin checks, no state change on GET, 5-step Route Handler checklist (422, `no-store`, `nosniff`) |
| Proxy, separate backend, headers | Proxy only routes; backend never called from the browser; security headers and CSP |
| Data and migrations | Forward-only migrations, constraints, validated JSON columns |
| UI and design system | shadcn/ui + lucide + sonner defaults, pure `ui/` primitives, tokens, shared patterns, accessibility |
| Page layouts | List, detail, settings and form shapes with header structure and max widths |
| Skeletons (MANDATORY) | 7 rules, anti-patterns and a reference component: mirror the real layout and dimensions |
| Empty states (MANDATORY) | Three cases with three copies (no data, no results, no permission), placement, reference code |
| Feedback and errors | Toasts, field errors, specific confirm copy, no raw errors shown |
| Dialogs, interaction states, responsive | Reset on open, footer order, hover/focus/disabled classes, reduced motion, 360px, drawers, touch targets |
| Typography and icons | Class table for every text role, fonts, input size on mobile, icon sizes |
| Text length | Reading width, paragraph length, title, label and message length, truncation |
| Copy and i18n | Tone, terms; no hard-coded strings, key parity (hook-checked), namespaces, ICU plurals |
| Components (ENFORCED) | 80–150 lines (250 max), one per file, sections and dialogs split, no logic in JSX, props drilling ≤ 2, splitting example |
| Comments (ENFORCED) | Opening JSDoc on every file (what it does and does NOT), documented props types, JSDoc on non-obvious exports, why-only inline comments |
| React patterns | Server vs client, React Hook Form + Zod with a shared schema, effects with cleanup, state placement, immutable updates |
| Mutations | Server Actions or one client, revalidation, optimistic updates with rollback, feedback on every mutation |
| Permissions in the UI | One helper, one typed catalog, checked in the scope where granted, UX only |
| Code style and cleanliness | Function limits, naming, import order, errors, rules enforced by lint, no dead code or leftovers |
| Dates and timezones | Timestamp vs calendar day vs relative period, one reference timezone, forbidden APIs |
| Performance | No waterfalls, no N+1, small client bundles, Core Web Vitals targets |
| Requests from the client | Dedup with cache + in-flight map, batched id lookups, no per-row fetching, lazy pickers, debounce |
| Tests | TDD, table tests, in-memory repositories, actions tested for bad input and bad callers |
| Final checklist | What must be true before saying "done" (BLOCKING) |
| Way of working | Plan first, ask only what matters, small steps, browser verification, stay in scope, never fake it, honest reports |
| Requests to other teams and changelog | Describe the problem not the solution; user-facing changelog entries |
| Agent team and sub-agent rules | Roles, order, exclusive file scopes, no git on the shared worktree, complete briefs, loop limits |

## The workflow

```
/new-feature "invite teammates by email"
   → intake: 2–4 questions on the forks that change the plan
   → parallel discovery: codebase patterns, data contract, UX, architecture, security
   → docs/plans/invite-teammates.md (decisions, risks, task board)

/build-feature invite-teammates
   → pre-flight gate
   → builder per task (parallel when files are disjoint) → gate after each
   → simplifier (split, dedupe, remove dead code) → gate
   → architect + security (+ ux, + performance) reviewers in parallel, only on green code
   → fix CRITICAL/HIGH (max 3 rounds, then ask) → browser check → pr-check → changelog → report
```

For small changes, just ask Claude: the contract and hooks apply all the same.

## Hooks in detail

| Check | When | Configure in `harness.env` |
|---|---|---|
| Protected files (`.env*`, keys) | before Edit/Write, blocks | `PROTECTED_FILES`, `PROTECTED_ALLOW` |
| Harness files (hooks, settings, `harness.env`, scripts) | before Edit/Write, blocks | not configurable |
| Lint auto-fix | after write, silent | `LINT_FIX_CMD` (fixed presets only) |
| File size (250 / 400 for tests) | after write | `MAX_LINES`, `MAX_TEST_LINES`, `SIZE_EXCLUDE` |
| Opening comment on every source file | after write | `HEADER_COMMENT_CHECK`, `HEADER_COMMENT_EXCLUDE` |
| Personal data in `console.*` | after write | `LOG_PATTERN`, `PII_FIELDS` |
| Secrets reaching the browser | after write | `PUBLIC_ENV_SECRET_WORDS`, `PUBLIC_ENV_ALLOW` |
| Leftovers (`console.log`, `any`, bare `@ts-ignore`) | after write | `CLEANLINESS_CHECK` |
| Tailwind palette classes (`bg-red-500`) | after write | `TAILWIND_COLOR_CHECK`, `TAILWIND_COLOR_FILES` |
| i18n key parity across `messages/*.json` | after writing a locale file | `I18N_DIR` (empty = off) |

Post-write hooks never undo the write: they exit with code 2 so Claude sees the finding and fixes
it immediately. Hooks are plain bash; `jq` is recommended (a `sed` fallback is built in).

### Security model

Hooks run automatically, without a permission prompt, so they must not become a way to run code:

- `harness.env` is parsed as `KEY='value'` data, never sourced: `$(…)` in a value stays text, and
  only the known harness keys are read (no `PATH`, `IFS`, `NODE_OPTIONS`…).
- `LINT_FIX_CMD` is never `eval`'d and must be exactly one of the presets
  `<pnpm exec|npx|yarn|bunx|bun x> <eslint --fix|biome check --write|prettier --write>`.
  Anything else is skipped with a message.
- Claude cannot edit the hooks, `settings.json`, `harness.env`, `gate.sh` or `check-diff.sh`
  through Edit/Write (hard-coded, so changing the config cannot lift it). Claude proposes changes;
  you apply them.
- Protected-file matching checks every form of the path: as given, with `.` / `..` resolved,
  symlink-resolved, and on Windows with the aliases Win32 applies (trailing dots and spaces like
  `.env.`, NTFS streams like `settings.json::$DATA`, 8.3 short names expanded). Matching is
  case-insensitive, done in pure bash, and ambiguous paths (segments like `...` or `. .`, `..`
  above the root, unexpandable short names) are blocked.

Edits through the Bash tool (e.g. `sed -i`) are outside hook reach: they go through Claude Code's
normal permission prompts, so do not blanket-allow write commands on `.claude/`.

## Requirements

- Claude Code
- A Next.js project with a `package.json`
- bash, perl (preinstalled on macOS and most Linux distros), `jq` recommended
- Windows: **Git for Windows** (it provides Git Bash and perl) — see below

### Windows

Claude Code runs hook commands in **Git Bash** on Windows. Without Git for Windows it falls back to
PowerShell, the `.sh` hooks cannot start, and every check (including the `.env` block) is silently
off. So:

1. Install **Git for Windows** (`winget install Git.Git`) and restart Claude Code. Git Bash includes
   bash, perl and the Unix tools the hooks use.
2. Optional but recommended: `winget install jqlang.jq` (the hooks fall back to `sed` without it;
   i18n parity needs jq).
3. Run the kit commands **in Git Bash**, not PowerShell or cmd:

   ```bash
   git clone https://github.com/angeloferrera/next-claude-harness ~/next-claude-harness
   cd /c/path/to/your-next-app          # Windows paths look like /c/Users/... in Git Bash
   ~/next-claude-harness/install.sh .   # or --update .
   bash .claude/gate.sh
   ```

What the kit already handles for you:

- Windows paths (`C:\project\src\a.ts`) are normalized, so file patterns and protections match.
- Scripts and `harness.env` are written with LF line endings, and a `.gitattributes` keeps them LF
  in your repo (a CRLF checkout would make bash fail). CRLF in `harness.env` is tolerated anyway.
- `chmod` is not needed: hooks are invoked as `bash <script>`.

WSL also works: install and run Claude Code inside WSL and treat it as Linux.

## Customizing

- **Limits and patterns:** edit `.claude/harness.env`.
- **Rules:** edit `CLAUDE.md`. Replace the defaults (shadcn/ui, lucide, sonner, class tables, page
  widths) with your own and delete sections that do not apply. Long reference material
  (architecture deep dives, runbooks) goes in `docs/`, linked from the documentation index.
- **Agents:** add a domain reviewer (e.g. `content-reviewer.md`) and list it in the Agent team table.
- **Turn a check off:** set its flag to `0` in `harness.env`, or remove the hook from `settings.json`.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `Unknown command: /fill-claude-md` (or `/new-feature`, `/build-feature`) | The commands exist only in a project where `install.sh` ran, not in this repository or other folders. Open Claude Code inside that project; if it was already open, restart the session. |
| `Unknown command: /merge-harness-update` after updating | The project had an install older than this command. Run `install.sh --update .` (it adds new files), then restart Claude Code. |
| `No package.json in …` | Run the installer from (or point it at) the root of the Next.js app. In a monorepo, install into the app folder. |
| `.claude/gate.sh` fails right after install | A script it calls is missing or broken. Fix `GATE` in `.claude/harness.env`, or fix the script, then rerun. |
| Claude says it cannot edit `harness.env`, `settings.json` or a hook | Intended: those files decide what runs automatically. Apply the change yourself. |
| Claude says it cannot edit `.env` | Intended. Put the variable name in `.env.example` and set the real value yourself. |
| `lint-fix: LINT_FIX_CMD … is not a supported preset` | `LINT_FIX_CMD` must be exactly `<pnpm exec\|npx\|yarn\|bunx\|bun x> <eslint --fix\|biome check --write\|prettier --write>`, or empty to disable. |
| A check is too strict for your project | Tune it in `.claude/harness.env` (limits, patterns) or set its flag to `0`. |
| Windows: hooks never fire, or errors like `bash: not found` / `$'\r': command not found` | Install Git for Windows and restart Claude Code (without Git Bash, hooks run in PowerShell). For `\r` errors, the scripts were checked out with CRLF: rerun `install.sh --update .` from Git Bash, which rewrites them with LF. |
| Hooks seem not to run | Check that `.claude/settings.json` contains the `hooks` block (it may be in `settings.json.harness-new` if you had one) and that the scripts are executable (`chmod +x .claude/*.sh .claude/hooks/*.sh`). Install `jq` if you can. |

## Development

```bash
bash tests/run.sh    # installs into a throwaway project and exercises every hook
```

## License

MIT

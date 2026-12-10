# next-claude-harness

A ready-to-install harness for building **Next.js** apps with **Claude Code**: a project contract
(`CLAUDE.md`), a team of specialized sub-agents, a plan → build → review workflow, and hooks that
enforce the rules on every file Claude writes.

It is opinionated for the modern Next.js stack: **App Router · React · TypeScript strict ·
Tailwind CSS · Zod · Vitest**. It works with pnpm, npm, yarn and bun.

```bash
git clone https://github.com/angeloferrera/next-claude-harness
./next-claude-harness/install.sh path/to/your-next-app
```

Then open Claude Code **inside your project** (restart the session if it was already open, so the
new commands are loaded) and run `/fill-claude-md`. The commands exist only in projects where the
installer ran, not in this repository.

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
5. **Progressive disclosure.** `CLAUDE.md` stays short; specs, plans and deep docs are linked from a
   documentation index with "when to read it".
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
    post-write-checks.sh      PostToolUse: size, PII in logs, client secrets, leftovers, colors
  agents/
    builder.md                implements one plan task with TDD
    architect-reviewer.md     layers, Server/Client boundary, contracts, cleanliness, tests
    security-reviewer.md      auth on actions/handlers, IDOR, secrets, PII, injection, abuse
    ux-reviewer.md            design system, states, a11y, typography, text length, copy
    performance-reviewer.md   waterfalls, N+1, bundle, rendering, Core Web Vitals
  commands/
    new-feature.md            /new-feature: writes docs/plans/<slug>.md, no code
    build-feature.md          /build-feature: builder → simplify → reviewers → fix → gate
    fill-claude-md.md         /fill-claude-md: tailors CLAUDE.md to your codebase
  skills/pr-check/SKILL.md    go/no-go checklist before a commit or PR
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
| Security | Auth everywhere, Zod, secrets, logs, output, abuse, production actions (BLOCKING) |
| Data and migrations | Forward-only migrations, constraints, validated JSON columns |
| UI and design system | Primitives, tokens, three states, accessibility, interaction |
| Typography and text length | Type scale, minimum sizes, reading width, paragraph and label length |
| Code style and cleanliness | File and function limits, opening comments, naming, no dead code or leftovers |
| Performance | No waterfalls, no N+1, small client bundles, Core Web Vitals targets |
| Tests | TDD, table tests, in-memory repositories, actions tested for bad input and bad callers |
| Final checklist | What must be true before saying "done" (BLOCKING) |
| Way of working | Plan first, ask only what matters, small steps, honest reports |
| Agent team and sub-agent rules | Roles, order, exclusive file scopes, no git on the shared worktree, complete briefs |

## The workflow

```
/new-feature "invite teammates by email"
   → reads CLAUDE.md, spec, code → asks product questions → docs/plans/invite-teammates.md

/build-feature invite-teammates
   → pre-flight gate
   → builder per task (parallel when files are disjoint) → gate after each
   → simplification pass
   → architect + security (+ ux, + performance) reviewers in parallel
   → fix CRITICAL/HIGH → re-check → pr-check → report
```

For small changes, just ask Claude: the contract and hooks apply all the same.

## Hooks in detail

| Check | When | Configure in `harness.env` |
|---|---|---|
| Protected files (`.env*`, keys) | before Edit/Write, blocks | `PROTECTED_FILES`, `PROTECTED_ALLOW` |
| Harness files (hooks, settings, `harness.env`, scripts) | before Edit/Write, blocks | not configurable |
| Lint auto-fix | after write, silent | `LINT_FIX_CMD` (fixed presets only) |
| File size (250 / 400 for tests) | after write | `MAX_LINES`, `MAX_TEST_LINES`, `SIZE_EXCLUDE` |
| Personal data in `console.*` | after write | `LOG_PATTERN`, `PII_FIELDS` |
| Secrets reaching the browser | after write | `PUBLIC_ENV_SECRET_WORDS`, `PUBLIC_ENV_ALLOW` |
| Leftovers (`console.log`, `any`, bare `@ts-ignore`) | after write | `CLEANLINESS_CHECK` |
| Tailwind palette classes (`bg-red-500`) | after write | `TAILWIND_COLOR_CHECK`, `TAILWIND_COLOR_FILES` |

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
- Protected-file matching is case-insensitive and follows symlinks.

Edits through the Bash tool (e.g. `sed -i`) are outside hook reach: they go through Claude Code's
normal permission prompts, so do not blanket-allow write commands on `.claude/`.

## Requirements

- Claude Code
- A Next.js project with a `package.json`
- bash, perl (preinstalled on macOS and most Linux distros), `jq` recommended
- Windows: use WSL or Git Bash

## Customizing

- **Limits and patterns:** edit `.claude/harness.env`.
- **Rules:** edit `CLAUDE.md`. Keep it under ~300 lines; move detail into `docs/` and link it from
  the documentation index.
- **Agents:** add a domain reviewer (e.g. `content-reviewer.md`) and list it in the Agent team table.
- **Turn a check off:** set its flag to `0` in `harness.env`, or remove the hook from `settings.json`.

## Development

```bash
bash tests/run.sh    # installs into a throwaway project and exercises every hook
```

## License

MIT

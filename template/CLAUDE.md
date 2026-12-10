@AGENTS.md

# CLAUDE.md — {{PROJECT_NAME}}

{{PROJECT_DESCRIPTION}}

This file is the project contract. It applies to you and to every sub-agent. If a request
contradicts it, stop and ask. Rules marked **(BLOCKING)** have no exceptions.

## Sources, in order of precedence

1. This file and `AGENTS.md`.
2. Technical decisions: `docs/decisions.md` (TODO: create it or point to your ADRs).
3. Area specifications in `docs/specs/`.
4. Work plans in `docs/plans/<slug>.md`, with the `{{TASK_PREFIX}}-NNN` task board.
5. Product requirements (TODO: link your PRD, if any).

When two sources disagree, the higher one wins. If the conflict changes what you build, ask.

## Commands

```bash
{{COMMANDS}}
```

**Gate (BLOCKING):** `.claude/gate.sh` must pass before you say a piece of work is done. If you
touched routes, `next.config.*`, the proxy/middleware or dependencies, run `.claude/gate.sh --full`
(it adds the production build). The commands are defined once, in `.claude/harness.env`.

## Stack

Next.js App Router · React · TypeScript strict · Tailwind CSS · Zod · Vitest ·
{{PACKAGE_MANAGER}}. TODO: versions, database, auth provider, hosting, AI/email/payment SDKs.

**This may not be the Next.js you know.** Before using a Next.js API, read the guide for the
installed version: `node_modules/next/dist/docs/` when it exists, otherwise the official docs for
the version in `package.json`. Heed deprecation notices. Never mix conventions from different
majors (e.g. `middleware.ts` vs `proxy.ts`, old vs new caching APIs).

## Architecture

### Routes

```
TODO: the route tree and who can reach each branch
/                     → public
/(auth)/*             → sign-in, sign-up
/(app)/*              → signed-in area (auth checked in every page, action and handler)
/api/*                → route handlers (webhooks, cron, exports)
/dev/ui/*             → design system gallery, 404 in production
```

### Code layers

```
src/config/            versioned domain constants. No logic.
src/lib/<domain>/      domain logic, one domain per folder:
  types.ts             domain types
  schemas.ts           Zod schemas for external input (forms, query strings, files, stored JSON)
  <rule>.ts            pure functions: no I/O, no Date.now(), no process.env
  repository.ts        data access interface
  memory.ts            in-memory implementation (tests, demo mode, gallery)
  <db>.ts              real implementation, starts with import "server-only"
  service.ts           use cases: compose rules and repositories, dependencies injected
  actions.ts           Server Action logic, testable without Next
  server-actions.ts    thin "use server" wrappers: auth → Zod parse → service
src/components/ui/     design system primitives: rendering only, never domain logic
src/components/<area>/ domain components
src/app/               routes: read data, compose components, no business rules
```

- **Dependencies point down.** `app` → `components` → `lib` → `config`. `lib` never imports from
  `components` or `app`. Pure rules never import repositories, Next, the database client or SDKs.
- **Every repository has two implementations**, memory and real, sharing a contract test suite
  where possible.
- **Time is injected** (`now: () => Date`). No `new Date()` without arguments in `src/lib/` outside
  the composition root.
- **External input is validated with Zod at the boundary.** No `as Type` on unvalidated data.
- **No duplication.** Logic in two files → extract it into `lib/`. Domain strings → the glossary.

### Next.js rules

- **Server Components by default.** `"use client"` only where state, effects or browser events are
  needed, as low in the tree as possible. Pass serializable props, never secrets.
- **Server Actions and Route Handlers are public endpoints.** Each one authenticates, authorizes
  and parses its input with Zod before doing anything, even if the UI hides it.
- **Server-only code** (database, secrets, privileged SDKs) imports `server-only`. Environment
  variables are read and validated in one module, never scattered `process.env` reads.
- **`NEXT_PUBLIC_` is public.** Never put a secret behind that prefix (a hook warns).
- **Every route segment with data has `loading.tsx` and `error.tsx`**, plus `not-found.tsx` where
  ids come from the URL. Call `notFound()` for missing or foreign resources (uniform 404).
- **Per-request data** follows the caching model of the installed Next version (read the docs).
  Sensitive responses (exports, personal data) are never cached.
- `next/image` for images, `next/font` for fonts, `generateMetadata` for titles. No `<img>` with
  remote sources, no layout shift.

### Reference examples

Before creating something, read the closest existing example and copy its shape.

| Kind | Example |
|---|---|
| Domain module (rules + service + repositories) | TODO `src/lib/<domain>/` |
| Server Action (`actions.ts` + `server-actions.ts`) | TODO |
| Route Handler | TODO `src/app/api/.../route.ts` |
| Page with loading / empty / error | TODO `src/app/.../page.tsx` |
| Form (client component + action) | TODO |
| Test of a pure rule / of an action | TODO |

## Product invariants (BLOCKING)

TODO: the rules that make this product what it is and that no feature may break.
Write them as facts, with the reason. Examples of the kind of thing that belongs here:

- An LLM never decides X: it only does Y. If the model fails, a static fallback is used.
- Users of role A never see individual data of role B.
- A published version of the content is immutable: a correction is a new version.

## Security (BLOCKING)

- **Authorization:** every page, Server Action and Route Handler checks the session and the
  caller's rights before reading or writing data. Layouts are not a security boundary: check in
  the page, action or handler too. Ids from the URL or a form are checked against what the caller
  may access (no IDOR).
- **Input:** Zod at every boundary, with length limits and closed enums.
- **Secrets:** never in code, tests or client components. `.env*` files are not edited (a hook
  blocks it): document new variables in `.env.example`.
- **Logs:** never emails, names, tokens, passwords or free text. Only ids and counts (a hook warns).
- **Output:** no `dangerouslySetInnerHTML` with data. Sensitive responses use
  `Cache-Control: no-store`. Errors shown to users carry no internal detail.
- **Database:** parameterized queries or the ORM only. TODO: row-level security, roles, tenancy.
- **Abuse:** rate limiting on public endpoints that send email, accept tokens or call paid APIs.
- **Production:** never apply migrations to production, push to the main branch, change production
  environment variables or delete data without the user's explicit confirmation in this conversation.

## Data and migrations

- One migration per change, forward only, idempotent where possible.
- New tables: constraints on enumerated values, foreign keys with an explicit delete behavior,
  a comment on their purpose. TODO: project-specific rules (RLS, retention, tenancy).
- JSON columns have a Zod schema and are validated on write and on read.
- Database types and the migration test are updated in the same change.

## UI and design system

- Use the primitives in `src/components/ui/` before writing new markup. If one is missing, add it
  there (no domain logic) and show it in the `/dev/ui` gallery with sample data.
- Design tokens only (TODO: where the Tailwind theme / CSS variables live). No palette classes like
  `bg-red-500`, no arbitrary colors, shadows or radii (a hook warns).
- Every data view has three explicit states: **loading** (skeleton with the content's shape),
  **empty** (what it means and the next action), **error** (what happened and how to retry).
- Accessibility: a label on every field, visible focus, contrast ≥ 4.5:1 for text and ≥ 3:1 for
  controls, real table headers, no information conveyed by color alone.
- Responsive: usable at 375px wide; TODO which areas must be fully usable on mobile.
- Interaction: one primary action per screen; destructive actions ask for confirmation and say what
  will be lost; forms validate on submit with the message next to the field; submit buttons show a
  pending state and cannot be clicked twice; nothing important hidden behind hover only.

### Typography

- Type scale from the theme only (TODO: list the steps, e.g. `text-xs` … `text-3xl`). No arbitrary
  font sizes, at most 2 font families and 3 weights.
- Body text at least 16px on mobile, line height 1.5 for paragraphs, 1.1–1.25 for headings.
- One `h1` per page; heading levels never skip.
- Numbers in tables use tabular figures (`tabular-nums`) and align right.

### Text length

- Reading width at most ~70 characters (`max-w-prose` or equivalent).
- Paragraphs at most 3–4 lines in the UI; longer explanations go behind "Learn more" or in docs.
- Headings under ~60 characters, button labels 1–3 words starting with a verb, toast and error
  messages one sentence (what happened + what to do).
- Long user content is truncated with an ellipsis and its full value available (tooltip, detail
  view). Layouts are tested with the longest realistic string, not the sample one.

### Copy

TODO: language, tone, form of address, terms to use and to avoid. Short sentences, no jargon, no
internal ids shown to users.

## Code style

- **One file, one responsibility.** Aim for 80–150 lines; the hard limit is in
  `.claude/harness.env` (a hook warns above it). Functions under 50 lines, nesting at most 3
  levels (use early returns). Dialogs and page sections go in their own files.
- **Every source file starts with a one-line comment** saying what it does and what it does not,
  after any `"use client"` / `"use server"` directive:
  `/** Computes a user's plan. Does not aggregate team plans. */`
- Comments explain why, not what. No comment restates the code; exported functions with
  non-obvious behavior get a short JSDoc (inputs, result, failure cases).
- Domain terms come from the glossary (TODO: path, e.g. `src/lib/glossary.ts`). One concept, one name.
- Names: components `PascalCase`, functions and variables `camelCase`, constants `UPPER_SNAKE`,
  files `kebab-case`. Booleans read as questions (`isOpen`, `hasAccess`).
- Prefer immutable data: return new objects, do not mutate arguments.

### Cleanliness

- No dead code, unused exports, unused dependencies or commented-out code: delete it, git keeps it.
- No `console.log` left behind, no `any`, no `@ts-ignore` / `eslint-disable` without a comment
  saying why.
- No `TODO` without a reason and an owner or a plan reference.
- Leave the files you touch at least as clean as you found them; do not reformat unrelated code
  in the same change.

## Performance

- Fetch on the server, in parallel (`Promise.all`), close to where data is used. No request
  waterfalls; no fetching in client effects when a Server Component can do it.
- Stream slow parts with `Suspense` instead of blocking the whole page.
- Queries: select only needed columns, paginate lists (TODO: default page size), index the columns
  you filter and sort on, no N+1 (load relations in one query).
- Client bundle: keep `"use client"` leaves small, import heavy libraries dynamically
  (`next/dynamic`) only where used, no full-library imports for one helper.
- Images through `next/image` with explicit size; fonts through `next/font`.
- Targets: LCP < 2.5s, INP < 200ms, CLS < 0.1 on a mid-range phone. TODO: how you measure them.
- Measure before optimizing; state the numbers in the report when performance was the goal.

## Tests (TDD)

- Failing test first, then the code, then the refactor.
- Pure functions get table tests with edge cases: empty, null, exact threshold, maximums.
- Services are tested with the in-memory repositories.
- Server Actions are tested through `actions.ts`, including invalid input and unauthenticated or
  unauthorized callers.
- Components: assert text, roles and values (Testing Library). No markup snapshots.
- TODO: Playwright for the critical flows, if used.

## Final checklist (BLOCKING)

Before saying "done":

1. **Gate:** `.claude/gate.sh` green (`--full` if routes, config or dependencies changed).
2. **Architecture:** layers respected, pure rules without I/O, two repository implementations,
   Zod at boundaries, no duplication.
3. **Security:** auth in every new page, action and handler; no secrets in client code; no
   personal data in logs; sensitive responses not cached.
4. **UI:** design system primitives and tokens, three states, accessibility, typography and text
   length rules, gallery entry, copy.
5. **Performance:** no waterfalls, no N+1, small client leaves.
6. **Files:** under the line limits, opening comment present, nothing dead or commented out.
7. **Honest report:** what is done, what was deferred and why, what is not verified.

## Way of working

1. **Plan first.** Anything beyond a one-line fix starts with a plan: goal, files, steps, risks,
   how it will be verified. For a feature, `/new-feature` writes it in `docs/plans/`. For a small
   change the plan is one sentence, but it exists.
2. **Ask only what changes the outcome.** Product choices go to the user; technical choices you
   make yourself and explain.
3. **Small steps, gate after each.** Never stack changes on a red gate.
4. **Report honestly.** Done, deferred, not verified. Never claim a check you did not run.

## Agent team

For non-trivial work (more than two files or a new route) use the role-based flow. Agents live in
`.claude/agents/`:

| Agent | Role |
|---|---|
| `builder` | Implements one `{{TASK_PREFIX}}-NNN` task in TDD, following this file |
| `architect-reviewer` | Layers, Server/Client boundary, contracts, duplication, cleanliness, tests |
| `security-reviewer` | Auth on actions and handlers, input, secrets, personal data, invariants |
| `ux-reviewer` | Design system, states, accessibility, typography, text length, copy (UI work) |
| `performance-reviewer` | Data fetching, queries, bundle, rendering, Core Web Vitals |

Order: builder → simplification pass → reviewers in parallel (UX only for UI work, performance for
data fetching, queries or new pages) → fix every CRITICAL and HIGH → re-run the reviewer that found
a CRITICAL → gate. `/new-feature` writes the plan, `/build-feature` executes it, the `pr-check`
skill runs the final checklist.

### Rules for sub-agents

- **Parallel by default** for independent work: exploration of separate areas, multi-dimension
  reviews, tasks on disjoint files. Sequential when one task needs another's output.
- **Exclusive file scope.** Every agent that writes gets an explicit list of files it owns; two
  agents never write the same file. Shared files are changed by the orchestrator, at the end.
- **No git on the shared worktree.** Sub-agents never run `git stash`, `checkout`, `reset`,
  `commit` or `push`: it destroys other agents' work. Use separate worktrees when isolation is needed.
- **A complete brief.** Each agent receives: goal, files it owns, acceptance criteria, the docs to
  read (`CLAUDE.md` plus the relevant spec), and the report format expected back.
- **Reviewers do not edit.** They return findings with file:line, severity and a fix; the builder
  or the orchestrator applies them.
- **Verify, don't trust.** The orchestrator re-runs the gate after the agents finish, and reads the
  diff before reporting.

## Documentation index

Read the relevant document before touching an area.

| Document | When to read it |
|---|---|
| `docs/specs/<area>.md` | Before building anything in that area |
| `docs/plans/<slug>.md` | When executing or resuming a plan |
| TODO `docs/architecture.md` | Before structural changes |
| TODO `docs/env.md` | Before adding an environment variable |

## Known technical debt

TODO: files above the line limit, known shortcuts, areas to avoid copying. Fix them when you
touch them; never copy their patterns.

## Open decisions

TODO: questions not settled yet. Do not decide them silently: ask.

---
name: pr-check
description: Runs the final checklist of CLAUDE.md before a commit or a PR: diff checks (size, opening comments, PII, client secrets, leftovers, colors, i18n parity), gate, pattern consistency, security on entry points, changelog. Use it when a piece of work is finished and you want a go/no-go verdict.
disable-model-invocation: true
---

# pr-check

Run the steps in order. Stop and report at the first blocking step that is red.

## 1. Diff checks (blocking)

```bash
.claude/check-diff.sh
```

It checks every changed file for line limits, opening comments, personal data in logs, secrets
reaching the browser, leftovers, hard-coded Tailwind colors and i18n key parity. It also prints:

- `FULL_GATE` when the diff touches routes, Next config, proxy/middleware or dependencies;
- `ENTRY_POINTS` with the pages, Route Handlers and `"use server"` files to verify in step 4;
- `CHANGELOG` when UI files changed without a changelog entry.

## 2. Gate (blocking)

```bash
.claude/gate.sh          # add --full if step 1 printed FULL_GATE
```

## 3. Pattern consistency

For each new or changed screen:

- Uses one of the page layouts declared in `CLAUDE.md`.
- Loading: skeleton mirroring the real layout; buttons with spinner while pending.
- Empty: `EmptyState` with distinct copy for no data / no results / no permission.
- Errors: `ErrorState` with retry or a toast; never swallowed.
- Mutations: feedback on success and failure; optimistic ones roll back; dialogs reset on open.
- Components: one per file, sections and dialogs split, props typed and documented.
- No hard-coded user-facing strings (if translated).

## 4. Security (blocking)

- Every file listed under `ENTRY_POINTS` checks the session and the caller's rights, then parses
  input with Zod `safeParse`, before reading or writing data. Every exported function of a
  `"use server"` file counts. State-changing Route Handlers check `Origin`.
- No token in a response body, URL or browser storage; cookies only through the cookie module.
- No new `"use client"` file imports a server-only module or reads a non-public variable.
- Every new table has its access rules and constraints.
- `git diff HEAD | grep -nE '^\+'` shows no secrets and no personal data in log calls.

## 5. Changelog

If step 1 printed `CHANGELOG` and users will notice the change, run `/make-changelog`.

## 6. Verdict

GO if every blocking step is green; otherwise NO-GO with the list of what to fix, each with
file:line.

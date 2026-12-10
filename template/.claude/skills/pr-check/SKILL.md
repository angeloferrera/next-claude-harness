---
name: pr-check
description: Runs the final checklist of CLAUDE.md before a commit or a PR: gate, file limits, opening comments, personal data in logs, authorization on new entry points. Use it when a piece of work is finished and you want a go/no-go verdict.
disable-model-invocation: true
---

# pr-check

Run the steps in order. Stop and report at the first blocking step that is red.

## 1. Diff checks (blocking)

```bash
.claude/check-diff.sh
```

It checks every changed file for line limits, personal data in logs, secrets reaching the browser
and hard-coded Tailwind colors. It prints `FULL_GATE` when the diff touches routes, Next config,
proxy/middleware or dependencies, and `ENTRY_POINTS` with the pages, Route Handlers and
`"use server"` files to verify in step 4.

## 2. Gate (blocking)

```bash
.claude/gate.sh          # add --full if step 1 printed FULL_GATE
```

## 3. Opening comments

Every new source file in the diff starts with a one-line comment saying what it does and what it
does not (after any `"use client"` / `"use server"` directive).

## 4. Security

- Every file listed under `ENTRY_POINTS` checks the session and the caller's rights, then parses
  input with Zod, before reading or writing data. Every exported function of a `"use server"`
  file counts.
- No new `"use client"` file imports a server-only module or reads a non-public variable.
- Every new table has its access rules and constraints.
- `git diff HEAD | grep -nE '^\+'` shows no secrets and no personal data in log calls.

## 5. Verdict

GO if every step is green; otherwise NO-GO with the list of what to fix.

---
description: Fills the TODO sections of CLAUDE.md and harness.env from the actual codebase. Explores the repo, drafts stack, commands, architecture, reference examples and tech debt, and asks the user only for what code cannot tell (product invariants, open decisions).
allowed-tools: Agent, AskUserQuestion, Read, Write, Edit, Grep, Glob, Bash
---

# /fill-claude-md — Tailor the harness to this project

1. Read `CLAUDE.md`, `AGENTS.md` and `.claude/harness.env`.
2. Explore the repository (use parallel `Explore` agents on a large codebase): manifests and lock
   files, scripts, folder structure, entry points, data layer, UI layer, tests, CI config, existing
   docs and READMEs.
3. Fill every TODO you can answer from the code:
   - **Commands:** check the generated list against `package.json`; add data, seed, e2e scripts.
   - **Stack:** exact versions of Next.js, React, TypeScript, Tailwind, Zod, Vitest; database and
     ORM, auth provider, hosting, email/AI/payment SDKs. Note whether `proxy.ts` or
     `middleware.ts` is used and which caching model the installed Next version follows.
   - **Routes:** the real `src/app` (or `app`) tree, route groups, who can reach each branch,
     where the auth check lives.
   - **Code layers:** the layers that actually exist. If the code does not follow the default
     `src/lib/<domain>` layering, describe what exists and mark the target in one line.
   - **Design system:** where tokens live (Tailwind theme, CSS variables), the primitives folder,
     the type scale, whether a `/dev/ui` gallery exists.
   - **Reference examples:** the cleanest existing file of each kind (not the biggest).
   - **Known technical debt:** source files above `MAX_LINES`, with line counts; client components
     that read private variables; Server Actions without an auth check.
   - **harness.env:** check that `GATE`, `GATE_FULL`, `LINT_FIX_CMD`, `CODE_EXTS` and
     `TEST_PATTERNS` match the project. You cannot edit this file (a hook protects it): list the
     exact lines to change in your report for the user to apply. Run `.claude/gate.sh` once and
     report the result.
4. Ask the user (`AskUserQuestion`, at most 4 questions) for what the code cannot tell you:
   product invariants, privacy rules, copy language and tone, open decisions.
5. Remove the sections that do not apply (for example UI on a backend-only repo) and the template
   comments. Keep `CLAUDE.md` under ~300 lines: move long detail to `docs/` and link it from the
   Documentation index.
6. Never invent. When unsure, leave a precise TODO and list it in your report.
7. Report: sections filled, sections left TODO and why, gate result.

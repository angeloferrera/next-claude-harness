# AGENTS.md — {{PROJECT_NAME}}

Short brief for every coding agent working in this repository (Claude Code, sub-agents, and other
tools that read `AGENTS.md`). The full contract is in `CLAUDE.md`.

- Read `CLAUDE.md` before writing code: architecture, Next.js rules, invariants, security, checklist.
- This may not be the Next.js you know: read the installed version's docs
  (`node_modules/next/dist/docs/` when present) before using a Next.js API.
- Read an existing example of the same kind before creating a new one (a service, a repository,
  a Server Action, a page) and copy its shape.
- One file, one responsibility: 80–150 lines, hard limit in `.claude/harness.env`. Every source
  file opens with one line saying what it does and what it does not.
- `src/components/ui/` only renders: domain logic lives in `src/lib/`.
- Server Components by default. Server Actions and Route Handlers authenticate and parse input
  with Zod before anything else.
- Pure functions have no I/O and no clock; time and repositories are injected.
- TDD with Vitest. Work is done only when `.claude/gate.sh` is green.
- Never edit `.env*`, push, deploy or touch production data without explicit confirmation.

---
description: Plans a feature with a team of agents, without writing product code. Targeted intake questions, parallel discovery (codebase patterns, data contract, UX, architecture, security), then a detailed plan in docs/plans/<slug>.md with decisions, risks and a task board (files, acceptance criteria, dependencies, parallelism).
argument-hint: [feature description, even one line]
allowed-tools: Agent, AskUserQuestion, Read, Write, Edit, Grep, Glob, Bash
---

# /new-feature — Plan a feature

Requested feature: **$ARGUMENTS**

## 0. Intake (targeted questions)

1. Read `CLAUDE.md`, `AGENTS.md`, the decisions document and the area spec in `docs/specs/` if it
   exists. If `$ARGUMENTS` is empty, ask the user to describe the feature first. If the feature
   touches the product and has no spec, propose writing one first (`docs/specs/_template.md`).
2. Derive what you can **on your own** from the code and the request: likely screens, data,
   similar features already built. Do not ask what you can verify.
3. Use **`AskUserQuestion`** only for forks that really change the plan: 2–4 questions, each with
   concrete options. Typical forks (adapt them, do not copy mechanically):
   - **Surfaces** (multi-select): which pages, dialogs, settings or emails are involved.
   - **Data** (single): existing data and endpoints / new table or endpoint needed / client-only.
   - **Size and risk** (single): S (1–2 files) / M (3–6 files) / L (several areas).
   - **Product choices** raised by the request (single vs multiple, who may do it, limits).
4. Do not start discovery until blocking forks are settled. For everything else, choose a sensible
   default and state it in the plan.

## 1. Discovery (agents in parallel)

Launch the agents **in one message**, sizing the fan-out to the chosen size (S = the first two;
L = all). Each receives the request, the intake answers and the files to look at.

| Agent | Purpose | Returns |
|---|---|---|
| `Explore` on the codebase | Patterns and components to reuse, similar features, where the feature plugs in (route group, layout, providers), reference files | file:line list of what to reuse, not rewrite |
| `Explore` on the data layer / backend contract | Do the tables, endpoints or actions exist? Shapes, validation, errors | map with file:line and examples, or "missing" |
| `ux-reviewer` | UX direction: which declared page layout, skeleton to mirror, the three empty states, error and loading states, copy | UX spec bound to the design system |
| `architect-reviewer` | Data flow, file breakdown (≤ 250 lines each), hooks and providers, risks | blueprint with files to create or change and build order |
| `security-reviewer` | Threat model of the inputs and entry points involved (auth, IDOR, CSRF, Zod, tokens, PII) | binding security requirements |

- If the data exploration says **missing** and another team owns it, stop on that branch, tell the
  user, and describe the need as a problem (CLAUDE.md → Requests to other teams). The plan can still
  be written with that part marked *blocked*.
- **One discovery round only.** If an agent comes back incomplete, fill the gap with a targeted
  read yourself instead of relaunching.

## 2. Plan (you, in the main thread)

Write `docs/plans/<slug>.md` from `docs/plans/_template.md`, with `status: planned` and:

- Goal and scope (in and out)
- Data contract (verified, with file:line) and data model / migrations
- UX target (layout, states, copy) and security requirements from discovery
- Decisions (product and technical), each with its reason; defaults you chose are listed as such
- Task board: for each task an id (`{{TASK_PREFIX}}-NNN`), title, files it owns, verifiable
  acceptance criteria, dependencies, `parallel: yes/no`. Tasks that write the same file are never
  parallel.
- Risks and open questions
- Repo constraints the builder must respect (from `CLAUDE.md`)

## 3. Close

Do not write product code. End with the plan's path, a 5-line summary, the open questions, and
the hint `/build-feature <slug>`.

---
description: Executes a plan from docs/plans/<slug>.md. Runs the builder agent on each task (in sequence or in parallel as the plan says), the simplifier, then the reviewers with a bounded fix loop and the gate. Never pushes or touches remote data without confirmation.
argument-hint: [plan slug — optional, defaults to the only plan with status planned or building]
allowed-tools: Agent, AskUserQuestion, Read, Write, Edit, Bash, Grep, Glob, Skill
---

# /build-feature — Execute a plan

Plan: **$ARGUMENTS**

## 0. Resolve the plan

If `$ARGUMENTS` is empty, use the only plan in `docs/plans/` with `status: planned` or `building`;
if there are several, ask which one. A plan in `building` is resumed from its first unticked task.

## 1. Pre-flight (blocking)

1. Read `CLAUDE.md` and the whole plan.
2. The gate must be green before starting: `.claude/gate.sh`. If it is red, stop and report.
3. Open questions in the plan that change the implementation: settle them with the user first.
4. Set `status: building` in the plan's frontmatter.

## 2. Build

- Tasks with dependencies run in order. Tasks marked `parallel: yes` on disjoint files run together.
- Give each task to a `builder` agent with a complete brief: task text, acceptance criteria, the
  exclusive list of files it owns, the spec to read, the report format. Remind it: no git commands.
- After each task: `.claude/gate.sh`. Red → send the errors back to the builder; do not move on.
- Tick the task on the plan's board when it is green.
- Run the `simplifier` agent on the changed files: split oversized files, extract duplication,
  remove dead code, without changing behavior. Gate again.
- If the user asked for commits: one commit per task, conventional message, after its gate is
  green. Never push.

## 3. Review (bounded fix loop)

- Only on green code. In parallel: `architect-reviewer`, `security-reviewer`, plus `ux-reviewer` if
  the work touches UI and `performance-reviewer` if it touches data fetching, queries or adds pages.
- Fix every CRITICAL and HIGH; MEDIUM when cheap; list the remaining LOW.
- Re-run the reviewer that found a CRITICAL to confirm the fix.
- **At most 3 builder ↔ reviewer rounds per task.** Then stop and ask the user: reduce scope, or
  accept the remaining findings as debt (recorded in the plan).

## 4. Close

- Verify UI changes in the browser when the app runs locally (screenshot), otherwise list the
  manual checks.
- Run the `pr-check` skill; draft a changelog entry with `/make-changelog` if users will notice.
- Set `status: done` on the plan.
- Report: tasks closed, files, gate result, remaining findings, what the user must do (migrations
  to apply, variables to set, push to confirm).

## Firm rules

- Never push or deploy without explicit confirmation.
- Never invent endpoints, files or features outside the plan: if something is missing, stop and ask.
- Never mark a task done with a red gate, missing locale keys or incomplete wiring.
- A builder that fails or stalls: check the real state, finish or relaunch it, at most 3 attempts
  per task, then escalate.

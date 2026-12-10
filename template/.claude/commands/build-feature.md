---
description: Executes a plan from docs/plans/<slug>.md. Runs the builder agent on each task (in sequence or in parallel as the plan says), then the reviewers with a fix loop and the gate. Never pushes or touches remote data without confirmation.
argument-hint: [plan slug]
allowed-tools: Agent, AskUserQuestion, Read, Write, Edit, Bash, Grep, Glob, Skill
---

# /build-feature — Execute a plan

Plan: **$ARGUMENTS**

## 0. Pre-flight (blocking)

1. Read `CLAUDE.md` and the whole `docs/plans/$ARGUMENTS.md`.
2. The gate must be green before starting: `.claude/gate.sh`. If it is red, stop and report.
3. Open questions in the plan that change the implementation: settle them with the user first.
4. Set `status: building` in the plan's frontmatter.

## 1. Build

- Tasks with dependencies run in order. Tasks marked `parallel: yes` on disjoint files run together.
- Give each task to a `builder` agent with a complete brief: task text, acceptance criteria, the
  exclusive list of files it owns, the spec to read, the report format. Remind it: no git commands.
- After each task: `.claude/gate.sh`. Red → fix before moving on.
- Run the `simplifier` agent on the changed files: split oversized files, extract duplication,
  remove dead code, without changing behavior. Gate again.

## 2. Review

- In parallel: `architect-reviewer`, `security-reviewer`, plus `ux-reviewer` if the work touches UI
  and `performance-reviewer` if it touches data fetching, queries or adds pages.
- Fix every CRITICAL and HIGH; MEDIUM when cheap; list the remaining LOW.
- Re-run any reviewer that found a CRITICAL to confirm the fix.

## 3. Close

- Run the `pr-check` skill.
- Tick closed tasks on the plan's board (`[x]`) and set `status: done`.
- Report: tasks closed, files, gate result, remaining findings, what the user must do (migrations
  to apply, variables to set, push to confirm).

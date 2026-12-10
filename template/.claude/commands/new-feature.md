---
description: Plans a feature without writing code. Reads CLAUDE.md, the area spec and the existing code, then writes docs/plans/<slug>.md with context, decisions, risks and a task board (files, acceptance criteria, dependencies, parallelism).
argument-hint: [feature description]
allowed-tools: Agent, AskUserQuestion, Read, Write, Grep, Glob, Bash
---

# /new-feature — Plan a feature

Requested feature: **$ARGUMENTS**

1. Read `CLAUDE.md`, `AGENTS.md`, the decisions document and the area spec in `docs/specs/` if it
   exists. If the feature touches the product and has no spec, propose writing one first.
2. Explore the code the feature touches: domains, entry points, components, migrations.
3. Ask the user (`AskUserQuestion`) only about product choices that change the implementation.
   Make the technical choices yourself and explain why.
4. Write `docs/plans/<slug>.md` from `docs/plans/_template.md`, with `status: planned` and:
   - Goal and scope (in and out)
   - Decisions (product and technical), each with its reason
   - Data model and migrations
   - Task board: for each task an id (`{{TASK_PREFIX}}-NNN`), title, files, verifiable acceptance
     criteria, dependencies, `parallel: yes/no`
   - Risks and open questions
5. Do not write code. End with the plan's path and the hint `/build-feature <slug>`.

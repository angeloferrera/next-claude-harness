---
description: After `install.sh --update`, merges CLAUDE.md.harness-new and AGENTS.md.harness-new into the project's files. Adds new and improved generic rules from the kit while keeping every project-specific line already written. Deletes the .harness-new files when done.
allowed-tools: Read, Edit, Write, Bash, Grep, Glob, AskUserQuestion
---

# /merge-harness-update — Merge a harness update

For each pair that exists — `CLAUDE.md` + `CLAUDE.md.harness-new`, `AGENTS.md` +
`AGENTS.md.harness-new`:

1. Read both files completely. The current file holds **project content** (filled TODOs, stack,
   routes, invariants, reference examples, tech debt, custom rules). The `.harness-new` file holds
   the **new kit version** with generic rules and TODO placeholders.
2. Build the merged file:
   - **Keep every project-specific line** of the current file. Never put back a TODO the project
     already filled, never drop a custom rule or section the project added.
   - **Add sections and rules that are new in the kit**, in the position the kit puts them.
   - **Where a generic rule changed in the kit** and the project never customized it, take the kit
     wording. Where the project customized it, keep the project's version and list it in the report.
   - Keep the kit's section order; project-only sections stay where they are.
3. If a kit change contradicts a project decision (for example a different file limit or UI
   library), keep the project's choice and ask the user only if it changes how code is written.
4. Write the merged file, then delete the `.harness-new` file.
5. If `.claude/settings.json.harness-new` exists, you may not edit `settings.json` (a hook protects
   it): show the user the exact diff to apply and leave both files in place.
6. Run `.claude/gate.sh`.
7. Report: sections added, rules updated, project customizations kept where the kit differs,
   anything the user must apply by hand, gate result.

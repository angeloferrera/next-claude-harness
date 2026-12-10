---
description: Writes a user-facing changelog entry from a PR, branch, commit range or free description. Asks what kind of change it is and who sees it, writes it under "Unreleased" in CHANGELOG.md, and shows a preview. Never commits or pushes.
argument-hint: [PR number, branch, commit range or description — optional]
allowed-tools: AskUserQuestion, Read, Write, Edit, Bash, Grep, Glob
---

# /make-changelog — User-facing changelog entry

Source: **$ARGUMENTS** (empty → the current branch against the main branch).

## 1. Understand what changed

Read the diff and commit messages (`git log`, `git diff`, or `gh pr view` / `gh pr diff` for a PR).
Identify what a user can now do, see or no longer suffers from. Ignore refactors and tests.
If nothing is user-visible, say so and stop.

## 2. Ask (one `AskUserQuestion`, up to 3 questions)

- **Kind:** Added / Changed / Fixed / Removed / Security.
- **Who sees it** (if the app has roles): everyone, or which roles.
- **Title:** propose 2–3 options in plain user language (what they can do, not how it was built).

## 3. Write

- Create `CHANGELOG.md` if missing, following Keep a Changelog: `# Changelog`, then `## [Unreleased]`.
- Add the entry under `## [Unreleased]` → `### <Kind>`: one line title, optionally one or two
  sentences of detail. No ticket ids, file names or technical terms.
- If the app is translated and keeps a translated changelog (TODO), write every language.
- If the project has its own changelog system, follow it instead and say so.

## 4. Show

Print the entry as written and the file path. Do not commit, push, bump versions or tag.

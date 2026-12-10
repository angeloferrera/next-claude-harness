---
name: i18n-add
description: Adds one or more translation keys to every locale file at once (messages/<locale>.json), keeping key parity. Use it whenever new user-facing text is needed, so no locale is forgotten.
disable-model-invocation: true
---

# i18n-add

## Input

- Namespace (e.g. `projects`, or `common` for shared words).
- Keys with the text in the reference language, and any context needed to translate well
  (where the text appears, tone, placeholders like `{query}` or `{count}`).

## Procedure

1. List the locale files in the folder set by `I18N_DIR` in `.claude/harness.env` (default
   `messages/`).
2. Check the keys do not already exist (reuse `common` for save, cancel, error, retry…).
3. Add every key to **every** locale file, in the same position in the namespace, translated
   naturally for each language (not word for word). Keep placeholders identical; use ICU plurals
   for counts: `{count, plural, =0 {No items} one {# item} other {# items}}`.
4. Keep the files valid JSON with the existing indentation and key order.
5. Verify parity: every file must have the same key set.

   ```bash
   for f in messages/*.json; do echo "$f $(jq '[paths(scalars)] | length' "$f")"; done
   ```

6. Report the keys added and the text per locale.

## Notes

- Never leave a key with the reference-language text in another locale "to translate later".
- If a translation is uncertain (legal, brand terms), mark it in the report for the user to review.

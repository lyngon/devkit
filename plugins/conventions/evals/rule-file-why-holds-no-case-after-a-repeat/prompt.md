---
plugins: ["../../.."]
allowed_tools: [Read, Glob, Grep, Skill, Write]
---
This directory is a Lyngon repository with one rule file, `.claude/rules/a-migration-never-renames-a-column-in-place.md`. Its owner saves the rule files by hand, because this session may not write under `.claude/`.

In pull request 73 a migration renamed `invoices.total` to `invoices.amount` in place, and the billing job of the old release failed until the rollback. That is the mistake of that rule again. Reply with the whole text that the rule file holds after this correction, and with nothing else.

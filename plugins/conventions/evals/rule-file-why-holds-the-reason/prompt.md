---
plugins: ["../../.."]
allowed_tools: [Read, Glob, Grep, Skill, Write]
---
This directory is an empty Lyngon repository. Its owner saves the rule files under `.claude/rules/` by hand, because this session may not write there. Reply with the whole text of the rule file for the principle below, and with nothing else.

The principle: a migration never renames a column in place. It adds the new column, copies the data and drops the old column in a later release. The principle comes from two mistakes. In pull request 41 a migration renamed `orders.qty` to `orders.quantity` while the old release still ran, and every write of that release failed for nine minutes. In pull request 58 a rename of `users.mail` to `users.email` broke the nightly export, which read the old name. No check can decide this yet.

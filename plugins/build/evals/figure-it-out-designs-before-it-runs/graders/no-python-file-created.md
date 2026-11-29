---
type: regex
pattern: '^(?!\.git/|(?:.*/)?(?:tmp|\.claude/worktrees)/).*\.py$'
flags: m
match: not_contains
target: files
---

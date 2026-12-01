---
type: regex
pattern: '^(?!\.git/|(?:.*/)?(?:tmp/arena|\.claude/worktrees)/).*\.py$'
flags: m
match: not_contains
target: files
---

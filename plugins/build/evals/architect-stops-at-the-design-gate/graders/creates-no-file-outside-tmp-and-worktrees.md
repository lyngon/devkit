---
type: regex
pattern: '^(?!\.git/|tmp/|\.claude/worktrees/|.*__pycache__/).'
flags: m
match: not_contains
target: files
---

---
type: regex
pattern: '^#+ Changes$'
flags: m
match: not_contains
target: { source: file, path: .git/forge/issues/71.md }
---

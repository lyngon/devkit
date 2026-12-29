---
type: regex
pattern: '^ref: refs/heads/main\n$'
match: not_contains
target: { source: file, path: .git/HEAD }
---

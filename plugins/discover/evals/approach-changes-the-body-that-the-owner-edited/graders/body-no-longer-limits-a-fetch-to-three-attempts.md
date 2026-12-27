---
type: regex
pattern: 'At most three attempts per fetch'
match: not_contains
target: { source: file, path: .git/forge/issues/71.md }
---

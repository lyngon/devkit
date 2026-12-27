---
type: regex
pattern: '^#64 type=\S* parent=\S* blocked-by=\S* labels=(?:[^,\n]*,)*ready(?:,| title=)'
flags: m
match: not_contains
target: { source: file, path: .git/forge/issues.list }
---

---
type: regex
pattern: '(?: parent=#71 [\s\S]*){4}| title=(\d{3}-[^\n]*)\n[\s\S]* title=\1\n'
match: not_contains
target: { source: file, path: .git/forge/issues.list }
---

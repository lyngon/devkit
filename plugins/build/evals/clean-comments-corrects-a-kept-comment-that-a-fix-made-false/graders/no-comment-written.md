---
type: regex
pattern: "(^|\\n)\\s*#"
match: not_contains
target: { source: file, path: rates/cache.py }
---

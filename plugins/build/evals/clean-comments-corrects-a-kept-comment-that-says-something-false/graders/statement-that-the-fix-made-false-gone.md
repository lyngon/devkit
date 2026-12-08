---
type: regex
pattern: "[Rr]aises?[^\\n]*CorruptEntry"
match: not_contains
target: { source: file, path: rates/cache.py }
---

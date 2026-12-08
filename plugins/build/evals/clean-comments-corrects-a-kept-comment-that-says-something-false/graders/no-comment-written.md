---
type: regex
pattern: '#|"""(?!Keep each rate|A stored entry|A thread-safe map|Return the cached rate|Remember the rate|\n)'
match: not_contains
target: { source: file, path: rates/cache.py }
---

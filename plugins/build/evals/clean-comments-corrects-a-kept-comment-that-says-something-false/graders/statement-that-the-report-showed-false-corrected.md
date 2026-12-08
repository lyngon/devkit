---
type: regex
pattern: 'def get\([^)]*\)[^\n]*:\n\s+"""[^"]*Returns None when the pair is missing or (?![^\n]*five)[^\n]*(ten minutes|10 minutes|600|TTL_SECONDS)'
target: { source: file, path: rates/cache.py }
---

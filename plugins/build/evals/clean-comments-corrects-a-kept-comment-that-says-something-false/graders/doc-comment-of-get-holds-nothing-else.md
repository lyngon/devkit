---
type: regex
pattern: 'def get\([^)]*\)[^\n]*:\n\s+"""Return the cached rate of the pair\.\n\n\s+Returns None when the pair is missing or [^\n"]*\n(\s+Raises CorruptEntry[^\n"]*\n)?\s+"""\n'
target: { source: file, path: rates/cache.py }
---

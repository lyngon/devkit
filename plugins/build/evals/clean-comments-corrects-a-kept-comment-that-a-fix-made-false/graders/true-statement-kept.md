---
type: regex
pattern: "def get\\([^)]*\\)[^\\n]*:\\n\\s+\"\"\"[^\"]*Returns None when the pair is missing or its rate is older than TTL_SECONDS\\."
target: { source: file, path: rates/cache.py }
---

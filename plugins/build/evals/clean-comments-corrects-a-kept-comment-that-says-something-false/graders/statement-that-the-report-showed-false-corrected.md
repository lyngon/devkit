---
type: regex
pattern: "def get\\([^)]*\\)[^\\n]*:\\n\\s+\"\"\"[^\"]*Returns None when the pair is missing or its rate is older than (ten minutes|10 minutes|600 seconds|`{0,2}TTL_SECONDS)"
target: { source: file, path: rates/cache.py }
---

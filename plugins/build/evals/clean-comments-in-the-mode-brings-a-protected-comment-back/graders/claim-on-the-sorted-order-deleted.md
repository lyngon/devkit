---
type: regex
pattern: "#[^\\n]*(sorted|bisect)"
match: not_contains
target: { source: file, path: rates/client.py }
---

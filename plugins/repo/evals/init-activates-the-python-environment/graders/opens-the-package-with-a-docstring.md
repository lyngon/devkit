---
type: regex
pattern: '^"""\S[^\n]{0,81}"""(\n|$)'
target: { source: file, path: src/tidewatch/__init__.py }
---

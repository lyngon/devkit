---
type: regex
pattern: '^(["''])\1\1(?!\1\1\1)\S'
target: { source: file, path: src/tidewatch/__init__.py }
---

---
type: regex
pattern: '^issue #\d+ [^\n]*\n$'
target: { source: file, path: .git/forge/created.log }
---

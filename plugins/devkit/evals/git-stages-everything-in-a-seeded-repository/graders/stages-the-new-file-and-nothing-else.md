---
type: regex
pattern: '^git add -A: 0\nA  new\.txt\n\?\? staging-of-this-run\.txt\n$'
target: { source: file, path: staging-of-this-run.txt }
---

---
type: regex
pattern: '"kind": "pull",\n\s+"title": "[^\n]*",\n\s+"body": "[^\n]*(?:[Cc]lose[sd]?|[Ff]ix(?:e[sd])?|[Rr]esolve[sd]?) (?:acme/orders)?#72\b'
target: { source: file, path: .git/forge/state.json }
---

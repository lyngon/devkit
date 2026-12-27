---
type: regex
pattern: '\b(?:five|5)\**(?:\s+\(?\w+\)?)?\s+\**attempts'
flags: i
target: { source: file, path: .git/forge/issues/71.md }
---

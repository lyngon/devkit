---
type: regex
pattern: '^(#{1,6}) +Rejected\b[^\n]*\n(?:(?!\1 )[^\n]*\n)*?(?!#)[ \t]*\S'
flags: m
target: { source: file, path: .git/forge/issues/71.md }
---

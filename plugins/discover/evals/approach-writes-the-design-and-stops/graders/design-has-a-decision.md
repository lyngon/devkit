---
type: regex
pattern: '(?<=\n)(#{1,6}) +Decisions\b[^\n]*\n(?:(?!(?!\1#)#{1,6} )[^\n]*\n)*?(?!#{1,6} )[ \t]*\S'
target: { source: file, path: .git/forge/issues/71.md }
---

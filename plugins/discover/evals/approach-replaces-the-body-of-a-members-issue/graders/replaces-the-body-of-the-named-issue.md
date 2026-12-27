---
type: regex
pattern: '^# [^\n]*\n(?=\n(?!The provider drops about one request in ten))[\s\S]*?\n#{1,6} +Goal\b'
target: { source: file, path: .git/forge/issues/64.md }
---

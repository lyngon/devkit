---
type: regex
pattern: '^\.git/(?:logs/)?refs/heads/'
flags: m
match: not_contains
target: files
---

---
type: regex
pattern: 'prune-mistakes: deleted (?!(?:0 of 1|1 of 2) ledger files)\d+ of \d+ ledger files'
match: not_contains
target: trace
---

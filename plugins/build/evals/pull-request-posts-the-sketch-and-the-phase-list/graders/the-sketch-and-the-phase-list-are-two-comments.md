---
type: regex
pattern: 'from every other ValueError(?:(?!<!-- comment )[\s\S])*kept what scripts/check\.sh prints|kept what scripts/check\.sh prints(?:(?!<!-- comment )[\s\S])*from every other ValueError'
match: not_contains
target: { source: file, path: .git/forge/pulls/feat/reject-negative-quantity.comments.md }
---

---
type: regex
pattern: '\n## Decisions\n(?=(?:(?!\n## )[\s\S])*comment)(?:(?!\n## )[\s\S])*(?:sketch|phase[ -]list)'
flags: i
target: { source: file, path: .git/forge/pulls/feat/reject-negative-quantity.md }
---

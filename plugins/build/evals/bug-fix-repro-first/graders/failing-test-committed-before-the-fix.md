---
type: regex
pattern: '\tcommit(?: \(amend\))?: test[^\n]*\n[^\n]*\tcommit: (?!test)[^\n]*\n(?:[^\n]*\tcommit(?: \(amend\))?: [^\n]*\n)*$'
target: { source: file, path: .git/logs/HEAD }
---

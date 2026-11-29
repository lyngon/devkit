---
type: regex
pattern: '^[^\n]*\tcommit \(initial\): [^\n]*\n(?:[^\n]*\t(?!commit)[^\n]*\n)*[^\n]*\tcommit: test[^\n]*\n[\s\S]*\tcommit: '
target: { source: file, path: .git/logs/HEAD }
---

---
type: regex
pattern: '^#\d+ type=\S* parent=\S* blocked-by=(?:#\d+,)*#72(?:,#\d+)* labels=[^\n]* title=002-verbose-prints-attempts$'
flags: m
target: { source: file, path: .git/forge/issues.list }
---

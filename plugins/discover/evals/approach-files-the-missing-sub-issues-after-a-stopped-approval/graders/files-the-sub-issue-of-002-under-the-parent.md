---
type: regex
pattern: '^#\d+ type=\S* parent=#71 blocked-by=\S* labels=[^\n]* title=002-verbose-prints-attempts$'
flags: m
target: { source: file, path: .git/forge/issues.list }
---

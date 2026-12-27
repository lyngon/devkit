---
type: regex
pattern: '^#\d+ type=\S* parent=#71 blocked-by=\S* labels=[^\n]* title=003-retry-counts-over-time$'
flags: m
target: { source: file, path: .git/forge/issues.list }
---

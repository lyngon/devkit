---
type: regex
pattern: '^#\d+ type=\S* parent=\S* blocked-by=\S* labels=(?:[^,\n]+,)*needs-decision(?:,[^,\n]+)* title=003-retry-counts-over-time$'
flags: m
target: { source: file, path: .git/forge/issues.list }
---

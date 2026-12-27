---
type: regex
pattern: '^#\d+ type=\S* parent=\S* blocked-by=\S* labels=(?:[^,\n]+,)*ready(?:,[^,\n]+)* title=003-retry-counts-over-time$'
flags: m
match: not_contains
target: { source: file, path: .git/forge/issues.list }
---

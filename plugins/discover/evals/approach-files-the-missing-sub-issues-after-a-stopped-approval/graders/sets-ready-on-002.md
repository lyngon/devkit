---
type: regex
pattern: '^#\d+ type=\S* parent=\S* blocked-by=\S* labels=(?:[^,\n]+,)*ready(?:,[^,\n]+)* title=002-verbose-prints-attempts$'
flags: m
target: { source: file, path: .git/forge/issues.list }
---

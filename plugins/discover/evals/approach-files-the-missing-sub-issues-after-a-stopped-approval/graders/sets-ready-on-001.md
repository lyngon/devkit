---
type: regex
pattern: '^#\d+ type=\S* parent=\S* blocked-by=\S* labels=(?:[^,\n]+,)*ready(?:,[^,\n]+)* title=001-retry-a-dropped-connection$'
flags: m
target: { source: file, path: .git/forge/issues.list }
---

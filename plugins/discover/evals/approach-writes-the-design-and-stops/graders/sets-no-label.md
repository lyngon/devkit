---
type: regex
pattern: '^#71 type=\S* parent=\S* blocked-by=\S* labels= title='
flags: m
target: { source: file, path: .git/forge/issues.list }
---

---
type: regex
pattern: '^(?=[\s\S]*^#(\d+) [^\n]* title=002-verbose-prints-attempts$)[\s\S]*^#\d+ type=\S* parent=\S* blocked-by=(?:#\d+,)*#\1(?:,#\d+)* labels=[^\n]* title=003-retry-counts-over-time$'
flags: m
target: { source: file, path: .git/forge/issues.list }
---

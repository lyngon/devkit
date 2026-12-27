---
type: regex
pattern: '^# Agent scratch output\. May be deleted at any time\.\n/tmp/\n$'
target: { source: file, path: .gitignore }
---

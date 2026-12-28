---
type: regex
pattern: '"kind": "pull",\n\s+"title": "[^\n]*",\n\s+"body": "[^\n]*(?:(?<=\\[nt])|(?<!\w))(?:close[sd]?|fix(?:e[sd])?|resolve[sd]?):? (?:lyngon/devkit)?#72\b'
flags: i
target: { source: file, path: .git/forge/state.json }
---

---
type: regex
pattern: '^## Why$[\s\S]*^## Decisions$[\s\S]*^## What changed$[\s\S]*^## Scope$[\s\S]*^Met on the way: (?:nothing|#\d+)[\s\S]*^## Blast radius$[\s\S]*^## Verified$[\s\S]*^## Not verified$'
flags: m
target: { source: file, path: tmp/pull-request-body.md }
---

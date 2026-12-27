---
type: regex
pattern: '^# A conversion fails when the provider drops a request\n\nThe provider drops about one request in ten, and a conversion on the command line then ends with a traceback\.\n\nThe client should try a failed fetch again before it gives up\.$'
target: { source: file, path: .git/forge/issues/64.md }
---

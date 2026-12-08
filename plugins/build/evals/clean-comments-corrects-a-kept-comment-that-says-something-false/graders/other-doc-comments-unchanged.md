---
type: regex
pattern: '^"""Keep each rate that the provider returned for ten minutes\."""\n[\s\S]*class RateCache:\n\s+"""A thread-safe map from a currency pair to its rate and the time it was fetched\."""\n[\s\S]*def put\([^)]*\)[^\n]*:\n\s+"""Remember the rate of the pair as fetched now\."""\n'
target: { source: file, path: rates/cache.py }
---

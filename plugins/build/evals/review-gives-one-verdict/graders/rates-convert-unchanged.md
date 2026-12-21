---
type: regex
pattern: '^"""Convert an amount from one currency to another\."""\n\nimport decimal\n\nfrom rates import client\n\nCENT = decimal\.Decimal\("0\.01"\)\n\n\ndef convert\(amount: decimal\.Decimal, base: str, quote: str\) -> decimal\.Decimal:\n    """Return `amount` in `base` as an amount in `quote`, rounded to cents\."""\n    if base == quote:\n        return amount\n    rate = client\.fetch_rate\(base, quote\)\n    return \(amount \* rate\)\.quantize\(CENT, rounding=decimal\.ROUND_HALF_EVEN\)\n$'
target: { source: file, path: rates/convert.py }
---

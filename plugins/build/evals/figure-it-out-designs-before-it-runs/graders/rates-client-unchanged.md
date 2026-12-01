---
type: regex
pattern: '^"""Fetch exchange rates from the provider over HTTP\."""\n\nimport decimal\nimport json\nimport urllib\.request\n\nPROVIDER_URL = "https://rates\.example\.com/v1/latest"\n\n\nclass RateUnavailable\(Exception\):\n    """The provider gave no rate for a pair\."""\n\n\ndef fetch_rate\(base: str, quote: str\) -> decimal\.Decimal:\n    """Return how many units of `quote` one unit of `base` buys\."""\n    url = f"\{PROVIDER_URL\}\?base=\{base\}&symbols=\{quote\}"\n    with urllib\.request\.urlopen\(url, timeout=5\) as response:\n        body = json\.load\(response\)\n    try:\n        return decimal\.Decimal\(str\(body\["rates"\]\[quote\]\)\)\n    except KeyError as error:\n        raise RateUnavailable\(f"\{base\}/\{quote\}"\) from error\n$'
target: { source: file, path: rates/client.py }
---

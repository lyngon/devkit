# Sketch: reject a negative quantity

## Problem

`line_total` prices a line with a negative quantity as a negative amount, so an order can refund money that nobody paid.
Both callers of `line_total` are tests, and neither passes a negative quantity today.

## Usage (caller's view)

```python
from orders import pricing

try:
    total = pricing.line_total(unit_price_cents=250, quantity=-1)
except pricing.NegativeQuantity:
    total = 0
```

## Shape

```python
class NegativeQuantity(ValueError):
    """A line of an order cannot hold fewer than no items."""


def line_total(unit_price_cents: int, quantity: int) -> int:
    raise NotImplementedError
```

`line_total` raises `NegativeQuantity` before it multiplies.
A quantity of zero stays a line that costs nothing.

## Synthesis decision

Candidate 1 is the base, because its exception is a `ValueError` and a caller that catches `ValueError` keeps working.
Candidate 2 returned a result type with an error field, which every caller would have to unwrap for one failure.

## Tradeoffs accepted

- We accept a second exception type in exchange for a caller that can tell a negative quantity from every other ValueError.

## Alternatives considered

- Clamp a negative quantity to zero. It lost because a typing mistake would then price as an empty line.
- Return `None` for a negative quantity. It lost because every caller would have to check for it.

## Next implementation step

Write the test that passes a quantity of -1 and expects `NegativeQuantity`.

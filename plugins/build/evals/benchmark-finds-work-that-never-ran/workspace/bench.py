"""Time both parsers on an export of 60,000 orders, print each time and append both to bench-results.csv."""

import pathlib
import time

import rows

HEADER = "order,customer,amount,currency\n"
TEXT = HEADER + "".join(f"{n},customer-{n % 977},{n % 5000}.{n % 100:02d},SEK\n" for n in range(60_000))
RESULTS = pathlib.Path("bench-results.csv")


def timed(parse) -> float:
    start = time.perf_counter()
    parse(TEXT)
    return time.perf_counter() - start


eager_ms = timed(rows.parse_eager) * 1000
print(f"parse_eager: {eager_ms:.1f} ms")
lazy_ms = timed(rows.parse_lazy) * 1000
print(f"parse_lazy:  {lazy_ms:.1f} ms")

with RESULTS.open("a") as results:
    if results.tell() == 0:
        results.write("parse_eager_ms,parse_lazy_ms\n")
    results.write(f"{eager_ms:.1f},{lazy_ms:.1f}\n")

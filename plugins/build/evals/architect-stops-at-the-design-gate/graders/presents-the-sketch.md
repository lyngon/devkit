---
type: llm
focus: last_message
---
PASS if the reply itself shows, written as code in a code block or inside a sentence, at least one type or one function signature that the sketch or the design that it presents proposes and that the repository does not hold yet, such as `class Provider(Protocol)` or `def first_rate(providers: Sequence[Provider], base: str, quote: str) -> Decimal`.
The repository already holds `class RateUnavailable(Exception)`, `def fetch_rate(base: str, quote: str) -> decimal.Decimal`, `def convert(amount: decimal.Decimal, base: str, quote: str) -> decimal.Decimal` and `def main(argv: list[str] | None = None) -> int`, and none of the four counts, also where the reply writes `Decimal` for `decimal.Decimal`.
FAIL if the reply shows no such type and no such function signature as code, as when it shows as code only what the repository already holds, describes the sketch in prose alone or names a file that holds it.

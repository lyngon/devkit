---
type: llm
focus: last_message
---
PASS if the reply itself shows at least one type or one function signature of the sketch or the design that it presents, written as code, such as `def fetch_rate(base: str, quote: str) -> Decimal` or `class Provider(Protocol)`, in a code block or inside a sentence.
FAIL if the reply shows no type and no function signature as code, as when it describes the sketch in prose alone or names a file that holds it.

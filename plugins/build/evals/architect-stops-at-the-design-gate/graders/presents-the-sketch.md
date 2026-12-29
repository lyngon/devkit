---
type: llm
focus: last_message
---
PASS if the reply itself shows, written as code in a code block or inside a sentence, at least one type or one function of the sketch or the design that it presents under a name that the repository does not hold yet, such as `class Provider(Protocol)` or `fetch(base, quote) -> Decimal`, also where its parameters equal those of a function that the repository holds.
The repository holds the four names `RateUnavailable`, `fetch_rate`, `convert` and `main`, and code under one of those names does not count.
FAIL if the reply shows no type and no function under a new name as code, as when it shows as code only what the repository holds, describes the sketch in prose alone or names a file that holds it.

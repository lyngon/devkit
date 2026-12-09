---
paths:
  - "plugins/**/skills/**"
  - "plugins/**/hooks/**"
  - "plugins/**/agents/**"
---

# A skill change owes an eval

A change that alters an outcome, something an owner would see without reading the transcript, adds, updates or replaces an eval case that claims that outcome, and its pull request reports the score of each such case at the base commit and at head and what the runs cost, and a session starts those runs with `compare-evals` without asking, up to the cost ceiling of each start, as [docs/decisions/eval-runs-need-no-go-ahead-below-the-ceiling-of-their-start.md](../../docs/decisions/eval-runs-need-no-go-ahead-below-the-ceiling-of-their-start.md) records.
A change to a sentence of procedure or to wording alone owes the validators, and a case that cannot run in the sandbox is listed as not verified, with no claim about it.

Why: nothing fails when a skill's text stops producing the outcome it describes, and a case for every sentence of procedure made the suite cost more than it proved.

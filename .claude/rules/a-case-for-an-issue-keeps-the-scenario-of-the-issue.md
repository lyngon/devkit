---
paths:
  - "plugins/**/evals/**"
---

# A case for an issue keeps the scenario of the issue

An eval case or a probe that stands for an issue keeps the scenario of that issue in its prompt and in its seed, with the cause that the issue names for the failure.
A run at the text before the change that passes where the issue says that a real session failed is read first as a scenario without that cause, as the bullet on a case for an issue in [docs/conventions/evals.md](../../docs/conventions/evals.md) describes with its runs.

Why: a case that passes on another scenario closes its issue while the failure stays, and nothing fails when a case leaves the scenario of its issue.

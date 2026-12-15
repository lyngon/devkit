---
paths:
  - "plugins/**/evals/**"
---

# A grader reads what the run left

A grader reads the outcome of its run: a file of the working directory, the list of created files, the commit log, a run record, or a reply, and exact words of a reply only where the text itself is the contract.
It reads a call or the trace only under one of the three exceptions that [docs/conventions/evals.md](../../docs/conventions/evals.md) names, `nothing-started`, `earlier-reply` or `file-read`, and its file names which.

Why: a grader on the steps of a run fails a run that reached the outcome another way, and three such graders failed on `main` in most runs before anyone ran them.

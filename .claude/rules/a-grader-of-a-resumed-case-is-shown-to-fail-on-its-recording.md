---
paths:
  - "plugins/**/evals/**"
---

# A grader of a resumed case is shown to fail on its recording

Where an eval case resumes a recorded session, a pull request that shows a grader of the case fail on a session uses a session that resumed that recording, whole or without the text that asks for or already holds what the grader reads, and names the text that was taken out.
A failure on a session without the recording shows nothing about the case, since that session differs from the case in more than that text.

Why: nothing fails when a grader is shown to fail on a session that its case does not run.

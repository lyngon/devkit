---
paths:
  - "plugins/**/evals/**"
---

# A grader of a resumed case is shown to fail on its recording

Where an eval case resumes a recorded session, a pull request that shows a grader of the case fail on a session uses a session that resumed that recording, whole or without the text that asks for or already holds what the grader reads, and names the text that was taken out.
A failure on a session without the recording shows nothing about the case, since that session differs from the case in more than that text.

Why: in pull request 363 a grader on the principle names in a reply was shown to fail only on a session without the recording, for two cases whose recorded summaries held such names, and the owner's review had it replaced in one case and had the other case deleted, and the grader that replaced it, on a read of a file that the recorded summary asks for, was shown to fail on such a session again, in 3 runs, before a start of 3 runs that resumed the recording without the text that asks for the read showed, in 2 of them, that the grader also passes for a delegate's read, and nothing fails when a grader is shown to fail on a session that its case does not run.

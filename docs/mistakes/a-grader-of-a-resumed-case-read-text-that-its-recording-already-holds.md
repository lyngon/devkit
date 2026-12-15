# A grader of a resumed case read text that its recording already holds

- **Date**: 2026-12-15
- **Caught in**: [fix(evals): grade what a run left in the reply, mode and correction cases of build](https://github.com/lyngon/devkit/pull/363)

For the two eval cases that resume a recorded session of `/build:auto`, the lead of the change for issue 311 chose a grader on principle names in the reply and showed it fail only on a fresh session that had no recording.
The recorded summary of each case already holds such names, so the grader could pass for the recording, which the review of the work trail found by reading the two histories.
The lead kept both cases and asked, and the owner's review of pull request 363 had one case deleted and the other grade the read of the mode's file.

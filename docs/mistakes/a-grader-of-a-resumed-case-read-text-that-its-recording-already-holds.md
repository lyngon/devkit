# A grader of a resumed case read text that its recording already holds

- **Date**: 2026-12-15
- **Caught in**: [fix(evals): grade what a run left in the reply, mode and correction cases of build](https://github.com/lyngon/devkit/pull/363)

For the two eval cases that resume a recorded session of `/build:auto`, the lead of the change for issue 311 chose a grader on principle names in the reply and showed it fail only on a fresh session that had no recording, although the recorded summary of each case already holds such names.
The owner's review of pull request 363 had that grader replaced, and the lead then showed the next grader, on a read of the mode's file that the recorded summary orders, fail on a fresh session again.
The review of the work trail named both, and the proof is now a run that resumes the recording without that order, which `docs/conventions/evals.md` asks of every such case.

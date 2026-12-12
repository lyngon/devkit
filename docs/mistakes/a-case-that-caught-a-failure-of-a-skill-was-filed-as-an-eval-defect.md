# A case that caught a failure of a skill was filed as an eval defect

- **Date**: 2026-12-12
- **Caught in**: [fix(evals): grade what a run left in the cases of discover, devkit and repo](https://github.com/lyngon/devkit/pull/341)

The grader `has-the-explainer-sections` of `how-explains-a-flow` failed in 6 of 6 runs, on `main` and at the head, and the lead posted it on the `eval-defects` issue because the change had not caused it.
The lead's own comment showed that the agent started `discover:how` in 1 of the 6 runs and used other headings in that run too, which is a failure of the skill that the grader caught.
The owner decided so in the review of pull request 341, and issue 347 tracks the failure.

# A pull request body gave its delegates' runs without saying whose they were

- **Date**: 2026-12-09
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

The body of pull request 344 listed timings, a comparison of 682 texts with main, 16 runs of another hook and three real sessions with their run counts, beside the three checks that the lead had run itself.
All of the first were runs of the two delegates that built the change, and the lead had read their reports and none of their outputs.
The second review of the work trail searched the lead's commands for a read of those outputs and found none, and the body now says which numbers are the delegates'.

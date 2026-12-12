# A trace row said end to end for a diff that was read in part

- **Date**: 2026-12-08
- **Caught in**: [feat(evals): give compare-evals a one-commit start and a cost ceiling](https://github.com/lyngon/devkit/pull/326)

The lead of the change for issue 309 logged that it had reviewed the implementer's commits "by reading the new program end to end and the diff of the fixture test".
It had read six ranges of `scripts/compare-evals.py`, 596 of its 1,197 lines, which left 28 changed lines unread, and the first 330 of the 391 lines of the test's diff.
The reviewer of the work trace counted the reads in the transcript against the diff, and the lead then read the rest, which held renames and the checks of the usage errors.

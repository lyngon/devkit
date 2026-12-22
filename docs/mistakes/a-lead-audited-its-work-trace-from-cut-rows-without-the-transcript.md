# A lead audited its work trace from cut rows without the transcript

- **Date**: 2026-12-22
- **Caught in**: [refactor(evals): remove the list of graders that await a rewrite](https://github.com/lyngon/devkit/pull/378)

The lead of the change for issue 313 walked the rows of its work trace from a table that it had printed with each row cut at 330 characters, which cut 26 of the 33 rows, and it did not open the transcript that `build:work-trace` names.
Its audit row said so and found no row to supersede, and its message to the owner said that it had walked the rows against the session.
The review of the work trace named rows that said more than had happened, and a second audit, which held the uncut rows against a digest of the transcript, found one more such row.

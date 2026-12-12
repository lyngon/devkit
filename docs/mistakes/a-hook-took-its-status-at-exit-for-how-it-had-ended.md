# A hook took its status at exit for how it had ended

- **Date**: 2026-12-12
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

To give a session start that died its identity line, the session start hook read `$?` in its exit function and took a status of 0 for a start that had finished.
When a signal ends bash, that status is the one of the last command, so under SIGTERM the hook printed a line with an empty reason, and at another moment one that said "failed with exit status 1".
The lead had found no defect in that shape, a review of the work trail ran the hook under two signals, and how the run ended is now state of its own.

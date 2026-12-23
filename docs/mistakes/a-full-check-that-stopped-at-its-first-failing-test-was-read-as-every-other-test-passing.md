# A full check that stopped at its first failing test was read as every other test passing

- **Date**: 2026-12-23
- **Caught in**: [fix(devenv): give every test of the full check /dev/null as its standard input](https://github.com/lyngon/devkit/pull/388)

Issue 382 says that every other test of the full check passed under a socket, because a search of the run's output for lines that start with `FAIL` printed the two checks of `test-live-mutation` alone.
The `enterTest` script stops at the first test that fails, and in the run that the lead of the fix made at the base, the 6 tests after `test-live-mutation` never ran, which the lead did not see in an output 346 lines shorter than that of the run under `/dev/null`.
The review of the work trace compared the two outputs, and the pull request lists the 6 tests as not run under a socket at the base.

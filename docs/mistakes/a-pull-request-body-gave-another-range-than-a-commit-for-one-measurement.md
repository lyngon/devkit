# A pull request body gave another range than a commit for one measurement

- **Date**: 2026-12-12
- **Caught in**: [fix(repo): escape every control character in the hook's context](https://github.com/lyngon/devkit/pull/344)

The body of pull request 344 said that a call of `json_string` took 0.21 to 0.28 ms in 12 timings, and the message of commit `03b0234` said 0.21 to 0.26 ms in 12 timings of the same sentence.
The delegate had timed twice, and the body took the second set without naming it.
The review put the two ranges side by side, and the body now names both sets.

# The comment audit runs before every pull request

`build:pull-request` runs `build:clean-comments` over the diff of every change, also a small change and a change without a code file, and never only on request, as `build:review` runs.
The owner decided this on 2026-12-08 on a census of 126 audits in real sessions between 2026-10-31 and 2026-12-01: 59 of them flagged code that a deleted comment was covering for, and of the 77 flags in the 40 most recent of those, 68 were fixed in code before the pull request, by a reading of each session.
An audit took 122 seconds at the median, and the owner accepts that time and a larger diff for the cleaner code.

## Considered options

- The audit runs on request only. The writer of a change cannot tell which change hides a flag, so most flags would never be raised, and the audit's hook and its delegation rule would have to stay for the audits that do run.
- No audit of a diff without a code file. 18 of the 126 audits had such a diff and none of them found anything, but an audit that finds nothing took 26 seconds at the median, which is less than a rule that takes judgment costs.

Enforced by: judgment

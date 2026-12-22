# A census chose its cases by the text of their seed scripts

- **Date**: 2026-12-22
- **Caught in**: [fix(evals): refuse what the stand-in gh does not act on, and let the lints read it](https://github.com/lyngon/devkit/pull/384)

To count the `gh` calls that kept runs made to the stand-in, the lead of the change for issues 340 and 348 read the traces of the cases whose seed script names the path of the program, and added six traces of a scratch case of another change.
Most cases reach the program through the seed of another case, as the report of the lead's own trace subagent lists, so the census read 33 traces where 93 were there, and rows of the work trace and two messages to the owner carried its counts.
The lead found that fault when its evidence script matched no case at the head, and the review of the work trace found that the scratch case was counted as a case of the suite.

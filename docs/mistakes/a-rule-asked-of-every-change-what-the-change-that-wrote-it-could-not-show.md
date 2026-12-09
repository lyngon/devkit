# A rule asked of every change what the change that wrote it could not show

- **Date**: 2026-12-09
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

The change for issue 323 added a rule that holds every clause of a condition to a check that fails without it, and first asked a change to loosen each pattern, which has no end.
Narrowed to one replacement by a pattern that matches anything, the rule was still not met by the change's own hook in two places: one replacement changes no outcome, and one never ends.
The two reviews of the work trail found each, and the rule now sends such a case to "Not verified" with the run that showed it.

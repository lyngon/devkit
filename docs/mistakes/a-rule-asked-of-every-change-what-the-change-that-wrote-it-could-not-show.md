# A rule asked of every change what the change that wrote it could not show

- **Date**: 2026-12-09
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

The change for issue 323 added a rule that holds every clause of a condition to a check that fails without it, and first asked a change to loosen each pattern, which has no end.
Narrowed to one replacement by a pattern that matches anything, the rule was still not met by the change's own hook in two places: one replacement changes no outcome, and one never ends.
It also named no unit, so three more removals, two default operators and an alternative of a regular expression, passed every check of the change that wrote it.
Two reviews of the work trail and the review of pull request 346 found these, and the rule now names what a clause is and sends a case that no check can fail for to "Not verified" with its run.

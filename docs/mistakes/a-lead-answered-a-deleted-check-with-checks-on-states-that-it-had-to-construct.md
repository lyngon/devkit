# A lead answered a deleted check with checks on states that it had to construct

- **Date**: 2026-12-22

The change for issue 313 removed the list of graders that await a rewrite, and with it the only case that held the commit hook `validate-graders` to `always_run`.
The lead had two cases added in its place, one on a commit that only deletes and one on the index, each on a state that a delegate had built, and it rested them on the rule on clauses, which binds a change that adds or changes a condition.
The delegate had named the rule on mechanisms beside its finding, the review of the work trace held both cases against that rule and against the owner's decision in issue 336, and both left the branch for lines under "Not verified".

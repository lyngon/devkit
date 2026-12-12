# A rule's sentence bound more than its title names

- **Date**: 2026-12-12
- **Caught in**: [fix(evals): grade what a run left in the cases of discover, devkit and repo](https://github.com/lyngon/devkit/pull/341)

The rule `a-count-is-printed-by-a-command-when-its-sentence-is-written` names a count in its title, and its sentence began "A number", which also binds a version, a date, a cost ceiling and the number of an issue.
The lead's brief had given the delegate that sentence, and the lead read the diff without holding the sentence against the title.
The owner approved the rule with "A count" in the sentence.

# An eval defect is a comment on the eval-defects issue

Eleven issues in two days each described one grader that a session had met broken in a case it did not change, and each cost a triage of its own.
A session that meets an eval defect outside the change at hand adds one comment to the one open issue that carries the label `eval-defects`, files no issue for it and fixes nothing in its own pull request.
The comment opens with the path of the grader, then gives the commit, the version of Claude Code, the number of runs and the quoted output, and a grader that an open comment already names gets a second one only when the failure differs.

## Consequences

- The pull request whose work met the defect names the issue on its line "Met on the way:", and the sentence before that line says that the number is the `eval-defects` issue and links the comment.
- The pull request that next changes the case fixes or deletes the grader, links the comments that name it in its body and hides them as resolved. A comment is hidden and never deleted, so the open defects can be counted.
- A run of the whole suite opens a new issue with the label and closes the old one. The body of the new issue is the result of the run, followed by each open comment of the old issue that the run did not reproduce.
- An owner may have the open comments settled without a run of the whole suite, in one pull request per plugin.
- A session that adds a comment while more than ten are open says so in its final message.
- An eval defect that lets a case of the change at hand pass wrongly is no such comment. It blocks that pull request.
- A failed grader is no eval defect when it failed because the reply broke a sentence of a skill or of the standing instructions. The case caught that failure of the reply, so the failure is no such comment and gets an issue of its own. The run in which the grader failed is a run that showed the problem, so the rule [an-issue-needs-a-run-that-showed-it.md](../../.claude/rules/an-issue-needs-a-run-that-showed-it.md) allows that issue.

Enforced by: judgment

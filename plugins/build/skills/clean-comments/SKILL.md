---
name: clean-comments
description: "Delete the comments of a change that its code should say instead: spawn the build:comment-auditor agent over the change, vet what it deleted and flagged, fix the accepted flags at their root, and encode each constraint that a comment claims. Use before a change goes to a pull request, and for 'no comments' or 'clean the comments'."
argument-hint: "[files or a diff, or nothing for the branch's diff]"
---

# Clean comments

Spawn the agent `build:comment-auditor`.
Act on accepted findings.

Defer to the auditor's fresh perspective.
Once the auditor has run, neither you nor a delegate brings a deleted comment back, writes a new one or rewrites one that the auditor kept.
When the auditor deleted a comment that an exception protects, reject its report, and the rerun that "Vet its report" asks for brings the comment back.
One edit of a kept comment is yours: when the auditor's report or a later fix shows that a statement in it is false, correct that statement, change nothing else of the comment, and name each correction in your reply.

The principles this skill names are files of `principles:index`.
Read each one before you apply it.

## Scope

Use the caller's files or diff.
Otherwise use the current diff against the base branch, the default branch unless the branch targets another, including the working tree.

## Who makes the changes

Under `/build:auto` you are its lead, and the lead writes no file of the change, by any tool, the shell included.
There a `build:implementer` delegate makes every change that the steps below ask for after the auditor's report: each fix, trivial or not, each encoding, and each correction of a kept comment.
Brief it as the mode's section "Subagents" says, and vet its diff as you vet the auditor's.
A revert with git stays yours.
Outside the mode you make these changes yourself.

## Steps

1. **Spawn the auditor.** Spawn the agent `build:comment-auditor` (the Agent tool's `subagent_type`). Pass the scope. Do not restate its rules.
2. **Vet its report.** Once its report is back, inspect it and its diff. Reject application-code edits, scope escapes, deletions that its exceptions protect, misstated `MUST KILL` reasons, and flags that treat kept intentional code as guilty. Reshape flags on our-code surprises stay actionable, and their deletions stand. A keep survives only with proof that an exception of the auditor's list protects it, and that list is in `${CLAUDE_SKILL_DIR}/../../agents/comment-auditor.md`. Audit missed scoped lint and type-checker suppressions. Correctness or safety suppressions stay actionable `MUST KILL`s. Reject a deletion only with an exact exception and scoped proof. Before accepting thin `IMPORTANT` or `do not remove` kills or keeps, have a subagent of its own invoke `discover:how` or `discover:why` on their symbol. If a kill is ambiguous, accept it. If a keep is refuted or still ambiguous, delete it. Revert one rejected report, and rerun the audit with a fresh auditor and the failure named. Reject a second, report it open, and end this skill as failed.
3. **Fix the trivial flags.** Fix trivial accepted flags without a design, by deleting a dead path, dropping a parameter, or using the real API. If any fix needs a shape, invoke `build:architect` once for the accepted set and surrounding code. Stop at its sketch, then continue here: it shapes, and "Fix at the root" implements.
4. **Fix at the root.** Implement the smallest root-cause fix in scope. Remove every named workaround. If the root cause is out of scope, land the smallest in-scope fix and report the rest open. The principles `fix-root-causes` and `redesign-from-first-principles` guide intent only. Neither authorizes widening the fence nor fixing instances outside it. Never bolt on symptom guards.
5. **Encode the constraints.** Constraint comments say `do not remove`, `do not change wording`, or `talk to X before changing`. Leave keeps about things we cannot change. For every other one, encode the constraint as the cheapest in-scope type, runtime check, test, or CI lint, then delete the comment, and name the encoding in your reply, so that the owner can reject it on the pull request. When no encoding fits in scope, delete the comment, report the constraint open, and sketch the out-of-scope work.
6. **Report.** Report the deletion count, reruns with the failure each one named, the sketch of `build:architect`, fixes, encodings, corrections of kept comments, unenforced constraints, and other open work.

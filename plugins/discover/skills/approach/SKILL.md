---
name: approach
description: "The owner's gate on a design: interview the owner on what only they can settle, file the design as one issue, or as a parent issue with one sub-issue per change, and stop until the owner approves it. Changes no tracked file. Only the operator starts it, as /discover:approach with the request."
argument-hint: "<the request to design>"
disable-model-invocation: true
---

# Approach

The operator started this skill to settle a design with the owner before anything is built.
The design is an issue on the forge, where the owner reviews it and where a later session reads it to build.
The skill ends at the owner's approval.

## What must hold

- The interview ran through `discover:interview`, in rounds until the frontier was empty, on what only the owner can settle: the goal, the scope, a product or preference call, a trade-off that no run can decide. What the repository or a run can answer was looked up and not asked.
- The terms were sharpened and the decisions were tested as `discover:domain-model` asks. Under this skill, what that skill would write into `CONCEPTS.md` or into a decision record is text of the design instead, and the change that builds the design writes the files.
- The session changed no tracked file, created no branch and made no commit.
- The design was filed when the frontier was empty, and not before. Until then the conversation holds the answers.
- The design is one issue with the parts below, of the type Feature where the repository has that type, and the session sets no label on it before the owner approves it.
- A fresh session that gets only the issue can build the change without this conversation. A session that goes on to build in the same conversation files the issue all the same.
- The reply that follows the filing links the issue and ends with one question as its last sentence, whether the owner approves the design.
- The approval is also the confirmation that `discover:interview` waits for, so no reply asks whether the owner shares an understanding.

## The parts of a design

A design has seven parts, in this order.
Each part stands under a heading that is its name, as in `## Goal`.
A part with nothing to say is left out.

- **Goal.** What the work is for and whom it serves.
- **Done when.** The done check. Each line is something that a reviewer can rerun or read, and it passes or fails. It names each term and each decision record that the change writes.
- **Constraints.** What must hold or must not change that is no line of the done check.
- **Decisions.** Each decision under a name of its own, with its reason. A decision that passes the admission test of `discover:domain-model` also has the whole text of its decision record here, with the path of its file.
- **Terms.** Each settled term as the entry that `CONCEPTS.md` gets, and each relationship between terms as the line that the section Relationships of that file gets.
- **Rejected.** Each alternative that was weighed, with the reason why it lost.
- **What is known.** Each fact with how it is known and its date, and what is not measured.

The design holds no plan by component, as the principle `prescribe-proof-not-steps` asks.
An issue body holds at most 65,536 characters.

## When the owner asks for a change

The session makes the change in the body of the issue and asks again.
The owner reviews the draft in the issue and may have edited it there.
So the body to change is the one that the forge holds in the turn of the edit, read in that turn, and never a copy from an earlier turn.
An issue that carries `ready` loses the label in a call of its own, which has ended before the call that changes the body starts.
One `gh issue edit` that takes a label off and writes a body sends the two writes side by side, so the body can change while the issue still carries `ready`.
The reply that follows the edit ends with the same question.

## The approval

`ready` marks an issue that a session can build, so no issue carries it while its body holds text that the owner has not approved.
When the owner approves a design of one change, its issue gets `ready`, after every other call of the approval.
An issue that carried `needs-decision` for want of a design loses that label then.
A label that the repository lacks is created by its name alone, without a description, before it is set.

The approval ends this skill.
The work then goes on under the standing instructions, and under `/build:auto` only when the operator starts it.

## A request for the design of an issue

When the request asks for the design of an issue that the forge holds, a program says where the design goes.
The program is run for that issue alone, and for no issue that the request names for another reason, such as an issue that a change waits for.
Run it from inside the repository before you file the design.

```sh
${CLAUDE_SKILL_DIR}/scripts/place-of-a-design.py <issue number>
```

It prints one line.

- On `in place`, the design replaces the body of that issue and gets no issue of its own. The issue keeps its type and its links, and the edit history of the forge keeps the old text. If the issue carries `ready`, the label comes off first, in a call of its own, as for a change that the owner asks for.
- On `a separate issue`, the design is a new issue whose Goal names the first issue, so that the forge links the two, and the first issue stays as it is. Whether the change that builds the design also closes the first issue is a line of the done check.

When the forge gives no answer, the program prints neither line, passes on the message of the forge and exits with status 1.
Tell the owner what it printed, and file nothing.
When the call names no issue number, the program prints its usage and exits with status 2, as for `#64` in a shell, where `#` starts a comment.
Run it again with the number alone, as `64`.
The answer is the program's alone, and no reading of the issue or of its author stands in for it.

## A design of several changes

A design that one pull request cannot deliver is a parent issue and one sub-issue per change, because a build takes one issue and its pull request closes that issue.
The owner reviews the parent only, and the session files the sub-issues when the owner approves.
Read [a-design-of-several-changes.md](references/a-design-of-several-changes.md) before you file such a design, change it or act on its approval.
It holds the form of the parent and of a sub-issue, and the order of the approval.

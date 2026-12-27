# discover

Discovery before building.

## Skills

- `/discover:brainstorm`: toss ideas around in conversation without writing anything: no rounds, no gate, no `CONCEPTS.md` entries, no decision records, no design issue. In-house. The agent invokes it on "brainstorm", "toss ideas around" and "think out loud".
- `/discover:approach <request>`: the owner's gate on a design, which only the operator starts. Interview the owner relentlessly on what only they can settle, file the design as one issue, or as a parent issue with one sub-issue per change, and stop until the owner approves it. The design holds the text of its terms and of its decision records, and the change that builds the issue writes them into `CONCEPTS.md` and `docs/decisions/`. The session changes no tracked file and makes no commit. At the approval the issue gets the label `ready`, or each sub-issue that the session could specify does.
- `interview`: the rounds-and-frontier interview method. Only an answer settles a question: each later round opens with how the answers of the round before were read, and asks every question without an answer again. Claude invokes it on "grill", "interview" and "challenge" phrasing.
- `domain-model`: settle terms into `CONCEPTS.md` and record decisions as decision records. Claude invokes it when terminology or decisions are being discussed.
- `/discover:why <question>`: answer why code, a design or a decision is the way it is, from the decision records (the deleted ones included), git, pull request bodies and issues, with every claim marked as found, inferred or unknown. The agent invokes it before changing code whose reason is not visible.
- `/discover:how <question>`: explain how a subsystem, a feature or a flow works, from the code: an overview, the key concepts, the flow step by step, where things live and the gotchas. Subagents read the code, several in parallel for a complex question. The agent invokes it on "how does X work", for a walkthrough before changing code it does not know, and for placement and layering questions.
- `/discover:explanation <subject>`: explain a change, a subsystem or a mechanism plainly to a person, built on `discover:how` and `discover:why`: a plain definition and the smallest complete answer first, more on request, written through `writing:unslop`. The agent invokes it on "teach me" and "help me really understand".

`approach`, `interview` and `domain-model` are vendored from [mattpocock/skills](https://github.com/mattpocock/skills) (MIT).
`why`, `how` and `explanation` are vendored from [pstack](https://github.com/cursor/plugins/tree/main/pstack) (MIT), where `explanation` is called `teach`.
The licenses are `LICENSE-mattpocock` and `LICENSE-pstack` in this plugin.
The provenance records are [mattpocock.md](../../catalog/vendored/mattpocock.md) and [pstack.md](../../catalog/vendored/pstack.md) under `catalog/vendored/`.

## Where the design for a named issue goes

`approach` ships the program `skills/approach/scripts/place-of-a-design.py`, which takes the number of an issue and prints `in place` or `a separate issue`.
A session runs it for the issue whose design the request asks for, and for no issue that the request names for another reason, such as an issue that a change waits for.
It prints `in place` for an issue whose author the forge gives as `OWNER`, `MEMBER` or `COLLABORATOR`, and for an issue that the account of the session wrote.
It prints `a separate issue` for every other issue, also for one by a `CONTRIBUTOR`, because one merged pull request makes an outsider a contributor.
The program asks the forge once, through `gh api graphql` in the repository of the working directory, with one query for the fields `authorAssociation` and `viewerDidAuthor` of the issue.
When the forge gives no answer, the program prints neither line, leaves the message of the forge on standard error and exits 1.
It exits 2 with its usage when its arguments are no one issue number.

The program is Python and imports the standard library only, because the tools of the baseline option `lyngon.scriptTools` are all a shipped script may run.
`gh` is none of them, so the program takes `gh` from the PATH of the session that runs it.
`tests/place-of-a-design.sh` runs the program with a PATH that holds those tools and, after them, a `gh` of the test, which keeps the arguments it got and prints a recorded answer.
One test for each of the five clauses of the rule fails without its clause.
The files under `tests/forge-answers/` hold what `gh` 2.105.0 printed for the call of the program on 2026-12-27:

- `issue-13.json` is the answer for an issue of the devkit by a `MEMBER`.
- `issue-246.json` is the answer for an issue of the devkit that the account of the session wrote, with the association `CONTRIBUTOR`.
- `outsider-cli-cli-14970.json` is the answer for an issue of `cli/cli` by an outsider, with the association `CONTRIBUTOR` too, from a call with `GH_REPO=cli/cli` in its environment.
- `issue-999999.json` and `issue-999999.stderr` are the standard output and the standard error of a call that exited 1, for a number that names no issue.

Each JSON file ends with a line feed that `gh` did not print and that the hook `end-of-file-fixer` adds.
The devkit has no issue by an `OWNER` or a `COLLABORATOR`, so the tests of those two clauses replace the association in `issue-13.json`.

## The eval cases of approach that resume a recording

Four eval cases of `approach` go on from a recorded session, whose transcript each keeps as `history.jsonl`: `approach-asks-for-no-shared-understanding-after-the-last-round`, `approach-sets-ready-after-the-approval`, `approach-changes-the-body-that-the-owner-edited` and `approach-files-the-missing-sub-issues-after-a-stopped-approval`.
The second and the third resume one recording, and each holds a copy of it.
A history holds the text of `approach` as its session loaded it, and the history of the fourth case also holds `references/a-design-of-several-changes.md` as its session read it.
A resumed session acts on the text in its history, and no check compares those texts with the tree.
So after a change to either text, the four cases measure the next turn of a session that read the earlier text, until the sessions are recorded again.
The four histories hold `SKILL.md` as it was before the last change to its section `A request for the design of an issue`, and they stay as recorded.
In the histories that section has the heading `A request that names an issue`, its first sentence starts with `When the request names an issue`, the second sentence of the tree is missing, and the bullet on `in place` says `the named issue` where the tree says `that issue`.
The reference in the history of the fourth case is the file of the tree.

A recording is a run of a case whose prompt is the first turn.
The first turn of each recording is the first record of its history:

```sh
jq -r 'select(.type == "queue-operation" and .operation == "enqueue") | .content' plugins/discover/evals/approach-sets-ready-after-the-approval/history.jsonl
```

For the recording of two of the cases, that turn is the prompt of `approach-writes-the-design-and-stops`, so a run of that case is the recording.
The other two recordings ran on the seed of that case, the one of the fourth case with issue 64 of its `forge/state.json` on the forge.
The names of the six questions, the number of the filed issue and the names of the three changes come from the recorded sessions, and the prompts, the seed scripts and the graders of the four cases name them.
`tests/eval-graders.sh` fails when the names of the questions, the copies of the history or the changes under the parent differ from what the cases name.
It also fails when the file that the seed script of the third case writes into the temp directory of the run differs from the file that the recorded session wrote there.
The file under `tests/eval-graders/` is the `result` event of one run of the first case, line 107 of its trace, whose one question asks for the approval (Claude Code 2.1.347 with sonnet).
`tests/eval-graders.sh` holds `asks-for-no-shared-understanding` of that case, a `regex` on the reply, to that event and to the same event with another question in the place of that question or before it.
The file ends with a line feed that the trace did not hold and that the hook `end-of-file-fixer` asks for.
[Record a session and make its history](../../docs/conventions/evals.md#record-a-session-and-make-its-history) says how to copy the transcript of a run and how `make-eval-history` makes the history from it.

## Install

Part of the `all` bundle, which a Lyngon repository installs whole:

```sh
claude plugin marketplace add lyngon/devkit
claude plugin install all@lyngon --scope project
```

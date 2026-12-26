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

## Install

Part of the `all` bundle, which a Lyngon repository installs whole:

```sh
claude plugin marketplace add lyngon/devkit
claude plugin install all@lyngon --scope project
```

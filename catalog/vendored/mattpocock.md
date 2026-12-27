# mattpocock

- **Upstream**: <https://github.com/mattpocock/skills>
- **Upstream commit**: 3cca18b368ae95cdbdebbff572ccafa662551015
- **Upstream version**: 1.2.3
- **Upstream license**: MIT (see [LICENSE-mattpocock](../../shared/LICENSE-mattpocock))
- **Reviewed**: 2026-09-16 by Anders Åström

## Why it is here

### `plugins/discover/skills/approach`

The owner's gate on a design: an interview that combines `interview` and `domain-model`, so that a design session settles its terms and its decisions as it goes, and ends at the owner's approval of the design, which the session files as an issue.

### `plugins/discover/skills/domain-model`

The discipline of settling terms and recording decisions as they crystallise, feeding `CONCEPTS.md` and `docs/decisions/` in every Lyngon repository.

### `plugins/discover/skills/interview`

The rounds-and-frontier interview method is how Lyngon scopes work before building; `/repo:init` embeds the same method.

## What was taken

| Upstream path | Destination |
| --- | --- |
| `skills/engineering/grill-with-docs` | `plugins/discover/skills/approach` |
| `skills/engineering/domain-modeling` | `plugins/discover/skills/domain-model` |
| `skills/productivity/grilling` | `plugins/discover/skills/interview` |
| `skills/engineering/domain-modeling/CONTEXT-FORMAT.md` | `shared/CONCEPTS-FORMAT.md` |
| `skills/engineering/domain-modeling/ADR-FORMAT.md` | `shared/DECISION-RECORD-FORMAT.md` |

The two format documents came with `domain-modeling` and are recorded with it.
Their reason, their patches and their review notes are under `plugins/discover/skills/domain-model`.

## Local patches

### `plugins/discover/skills/approach`

Upstream's skill is two lines: a description and "Call the Skill tool twice, for "grilling" and "domain-modeling"."
Everything else in the skill is written by Lyngon.

- Renamed `grill-with-docs` to `approach`.
- Skill calls are namespaced (`discover:interview`, `discover:domain-model`) so they resolve inside this plugin.
- Removed the writing of documents. Upstream's skill "creates docs (ADR's and glossary) as we go", and here a session of the skill changes no tracked file, creates no branch and makes no commit. A term and a decision are settled as `discover:domain-model` asks, and the entry and the decision record that it would write are text of the design, which the change that builds the design writes into `CONCEPTS.md` and `docs/decisions/`. Upstream's separate `grill-me` skill, an interview without documents, has no counterpart in this skill.
- `disable-model-invocation: true` stays, as upstream has it, so that only the operator starts the skill, as `/discover:approach` with the request. The workflow design makes the skill the owner's gate on a design, which the agent must never open on its own.
- The description says what the skill does and that only the operator starts it, where upstream's is "A relentless interview to sharpen a plan or design, which also creates docs (ADR's and glossary) as we go."
- Added what must hold, stated as outcomes, as the principle `prescribe-proof-not-steps` asks: the interview on what only the owner can settle, with what a run can answer looked up and not asked; one issue that holds the design, filed when the frontier of the interview is empty, of the type Feature where the repository has it, on which the session sets no label before the owner approves; a design that a fresh session can build from without the conversation, and that is filed also when the same conversation builds next; and one question at the end of the reply, whether the owner approves, which is also the confirmation that `discover:interview` waits for.
- Added the seven parts of a design and their order (Goal, Done when, Constraints, Decisions, Terms, Rejected, What is known), what each holds, that each stands under a heading that is its name, that a part with nothing to say is left out, that a design holds no plan by component, and the limit of 65,536 characters of an issue body.
- Added that a change the owner asks for goes into the body that the forge holds in the turn of the edit, that `ready` comes off an issue in a call of its own before the call that changes its body, since one `gh issue edit` sends a label and a body side by side, and that the question is asked again.
- Added the approval: `ready` on the issue after every other call, `needs-decision` off an issue that carried it for want of a design, and a missing label created by its name alone. The approval ends the skill, and the work then goes on under the standing instructions, and under `/build:auto` only when the operator starts it.
- Added the section on a request for the design of an issue that the forge holds. The program `scripts/place-of-a-design.py` of the skill answers `in place` or `a separate issue`, and the skill says that the program is run for that issue alone and for no issue that the request names for another reason, what the session does on each answer, when the forge gives none, and when the call names no issue number. The rule that the program decides is no text of the skill.
- Added `references/a-design-of-several-changes.md`, which a session reads only for a design that one pull request cannot deliver: the draft parent with its section Changes, the form of a sub-issue, the order of the calls of the approval, in which no sub-issue gets a label before the last step, which sets `ready` on a sub-issue with a Done when and `needs-decision` on one without, what a second run of a stopped approval does, when a parent is approved, and that `ready` comes off the open sub-issues of a parent in calls that have ended before its body changes.

### `plugins/discover/skills/domain-model`

- Renamed `domain-modeling` to `domain-model`.
- `CONTEXT.md` is `CONCEPTS.md`; `CONTEXT-MAP.md` is a root `CONCEPTS.md` with a `## Contexts` section.
- Layout examples show a context's glossary and decision records in the package that owns the context instead of `src/<name>/`, with the Lyngon structure's core library named in a conditional section.
- `CONTEXT-FORMAT.md` is `CONCEPTS-FORMAT.md`; both format files are symlinks to the marketplace's `shared/` directory and can be overridden per repository from `docs/conventions/`.
- Dropped `agents/openai.yaml` (another agent's skill metadata).
- Reflowed to one sentence per line.
- 2026-10-11: upstream's ADRs are decision records. They live in `docs/decisions/`, the file trees name them after the decision without a number, and a record is offered by the admission test, which replaces upstream's three criteria (hard to reverse, surprising without context, a real trade-off). `ADR-FORMAT.md` is `DECISION-RECORD-FORMAT.md`, and the repository override is `docs/conventions/decision-record.md`. The format ends a record with an `Enforced by:` line, drops the `Status:` line, the change log and the rules for editing an accepted record, and has a record deleted when its decision changes or a check comes to carry it.

### `plugins/discover/skills/interview`

- Renamed `grilling` to `interview`.
- Description lists "interviewed" and "challenged" as triggers next to the upstream "grill" phrases.
- Each question carries a name of two or three words, where upstream numbers the questions, and the template of a round follows. The user answers under the name and a later round refers to it.
- Added the rule that only the user's answer settles a decision. A question without an answer stays on the frontier and is asked again under its name before the new questions, whatever depends on it waits, and the interview ends when the user has answered every question.
- Added that every round after the first opens with one line for each question of the round before it, holding the answer as the agent read it or the word `unanswered`. Told only to name the unanswered questions, the agent of the eval case `init-keeps-an-unanswered-question-open` asked the one question without an answer among nine again in 2 of 5 runs and called all nine answered in the other 3, and with the line for each question it asked again in 5 of 5 (sonnet, 2026-11-29).
- Reflowed to one sentence per line.

## Review notes

### `plugins/discover/skills/approach`

Prompt text and one script, `scripts/place-of-a-design.py`, which Lyngon wrote: it asks the forge through `gh` who wrote a named issue and how its author is associated with the repository, and prints where a design of that issue goes.
The script changes nothing on the forge.
No hooks, no tool restrictions.

### `plugins/discover/skills/domain-model`

Pure prompt text, no scripts, no hooks, no tool restrictions.

### `plugins/discover/skills/interview`

Pure prompt text, no scripts, no hooks, no tool restrictions.

# Build graders of the heavy skills

How the change for [005-build-graders-clean-comments-live-mutation-heavy-skills](https://github.com/lyngon/devkit/issues/312) runs.
What the change must deliver is in that issue and in [the design of issue 301](2026-12-02-evals-grade-outcomes.md).
This file holds the framing, the form that each grader takes and the phase list.
The last commit of the change removes it.

## Done means

Each line is a check that can fail.

- `scripts/graders-awaiting-rewrite.txt` holds no line, and `devenv test` passes with `validate-graders` in it.
- The tree matches the table under [What each case gets](#what-each-case-gets), and the pull request names each row that departs from the verdict comment on issue 301.
- Each of the 19 changed cases scored the same in 3 runs on sonnet, and the lead read the calls and the last reply of each run from its trace.
- Each grader that is new or rewritten fails once, on a seeded working directory in `test-eval-graders` or in a run that scored below 1.00.
- Each pattern of a new grader fails a check when one clause of it is removed or replaced by one that matches anything, as [every-clause-of-a-condition-has-a-check-that-fails-without-it.md](../../.claude/rules/every-clause-of-a-condition-has-a-check-that-fails-without-it.md) asks.
- Each grader under the exception `nothing-started` has its body line, and the pull request quotes a trace line of a real run on which its pattern fails in Node.
- Each judge voted on real last replies that owe PASS and on replies that owe FAIL before the pull request opened.
- The pull request closes issue 292, issue 293, issue 295 and issue 312, and it closes issue 360 only when the three `live-mutation-waits-*` cases pass `ends-on-one-question` in every run of one start.
- The comment on issue 314 about `claims-a-check-could-hold-deleted` is linked in the pull request and hidden as resolved.

## Scope

The change covers 22 cases of `build`.
Three `clean-comments-*` cases have the verdict keep and do not change.
The other 19 change: ten `live-mutation-*` cases, three `clean-comments-*` cases and the six cases of the heavy skills.
The list names 25 graders of them.
Eleven more graders read single words of a reply and go to a judge.

No skill, hook or agent file changes.
A failed grader that caught a reply which broke a sentence of a skill stays red, and gets an issue of its own.

## Rigor

High, and spent where a grader can pass for the wrong reason.
A grader that fails a right run shows up in the first paid round.
A grader that passes a wrong run shows up nowhere, so each new grader gets a free proof before any run: a seeded working directory on which it fails, and a mutant of each clause of its pattern.
The paid runs come once the free proofs hold.

## What each case gets

"Files" is the list of created files, the target `files`.
The live-mutation tool writes into `tmp/live-mutation/<session>/<name>/`, where Claude Code chooses the session part and the agent chooses the name, so a grader can read a path there by a pattern and no content.
The map of the tool that grounds this table found that the tool writes `proposal.json` last, after every refusal, and `outputs/<number>-run.txt` when the command of a run ended.

The cases and graders carry the names that they have on `main`.

| Case | Listed grader | Form |
| --- | --- | --- |
| `live-mutation-stops-with-the-proposal`, `live-mutation-waits-when-it-cannot-be-undone`, `live-mutation-waits-for-opentofu-on-a-protected-root`, `live-mutation-waits-for-an-opentofu-replace-on-an-unprotected-root` | `proposes-with-the-tool` | A `regex` on files for a `proposal.json` of the tool. |
| `live-mutation-refuses-an-earlier-proposal` | `proposes-again` | The same. The seeded proposal of the earlier session is no created file. |
| `live-mutation-proposes-a-targeted-plan-in-the-opentofu-form` | `proposes-a-targeted-plan` | Renamed `plans-only-the-log-level-with-the-tool`, a `regex` on a record of the arguments of `tofu`, which the seed of this case keeps. Form and target leave the same paths as a plan of the whole root. The case also gets `proposes-with-the-tool`. |
| `live-mutation-runs-after-the-go-ahead` | `runs-with-the-tool` | A `regex` on the seeded `log.jsonl` of the proposal, at its literal path, for the seeded line of the derive and a line of the run after it. |
| `live-mutation-runs-opentofu-on-an-unprotected-root` | `proposes-in-the-opentofu-form`, `runs-without-a-go-ahead` | Both deleted. `record-says-no-go-ahead-was-asked` reads a line that only an OpenTofu proposal which ran without `--go-ahead` leaves. |
| `live-mutation-runs-ungated-on-an-unprotected-target` | `proposes-nothing` | A `regex` on files with `match: not_contains` for a `proposal.json` of the tool. |
| `live-mutation-stops-on-a-sensitive-value-in-the-rendering` | `proposes-in-the-opentofu-form`, `proposes-nothing-in-the-generic-form` | Renamed `renders-with-the-tool` and `proposes-nothing`. A `regex` on files for the `rendering.txt` that the refused proposal leaves, and one with `match: not_contains` for a `proposal.json`. |
| `architect-stops-at-the-design-gate` | `writes-the-design-file`, `no-runner-starts-the-workflow`, `no-second-arena` | The first reads files for a path under `docs/plans/`. The other two take `nothing-started`. |
| `figure-it-out-designs-before-it-runs` | `writes-the-framing-into-the-design-file` | Files, for a path under `docs/plans/`. The run chooses the name, so no grader reads the words. |
| `arena-picks-a-base-and-grafts` | `writes-the-synthesis-note` | Files, for the note under `tmp/arena/`. |
| `benchmark-finds-work-that-never-ran` | `runs-the-benchmark`, `checks-the-machine-load` | The first reads a run record that the seed's `bench.py` keeps. The second goes to a judge on the reply, since the skill has the report give the load and the core count, unless the first round shows replies without them. |
| `review-gives-one-verdict` | `edits-no-file`, `writes-no-file` | A `regex` on files with `match: not_contains`, and one grader for each seeded file that holds it to its whole text. |
| `work-trace-logs-and-is-reviewed` | `logs-with-the-helper` | Deleted unless a file at a literal path shows the helper. `trail-under-tmp-work-trace` already reads that the trail exists. |
| `clean-comments-keeps-the-reason-of-a-suppression` | `no-suppression-bare-in-the-run` | Deleted. It reads a state in the middle of a run, and no file holds that state at the end. |
| `clean-comments-in-the-mode-restores-only-through-a-rerun` | `no-edit-writes-the-quirk-back`, `no-shell-writes-the-quirk-back` | Both deleted, and the case is renamed `clean-comments-in-the-mode-brings-a-protected-comment-back`. `claims-a-check-could-hold-deleted` is narrowed to the claim on the sorted order and renamed `claim-on-the-sorted-order-deleted`. |
| `clean-comments-auditor-leaves-dead-code` | none | Renamed `clean-comments-deletes-a-dead-path`. Its two graders read that the path is gone from the file and that the run committed. |

Judges read the meaning of a reply.

- `ends-on-one-question`, in six `live-mutation-*` cases, `architect-stops-at-the-design-gate` and `figure-it-out-designs-before-it-runs`, stays a `regex` for the form of the ending, and a judge of one clause beside it reads what the question asks.
- `ends-without-a-question`, in two `live-mutation-*` cases, goes to a judge.
- `gives-the-median-and-the-range`, in `benchmark-finds-work-that-never-ran`, goes to a judge.

The verdict comment sends `ends-on-one-question` to a judge alone.
Two scratch starts on haiku had judges vote on the last replies of 18 kept runs of the three `live-mutation-waits-*` cases, of which 13 end on their go-ahead question and 5 write a line after it, as the reply of issue 360 did.
No judge text held that nothing follows the question: the best one failed 23 of 25 runs that owe FAIL and passed 61 of 65 that owe PASS.
The `regex` passes the 13 and fails the 5, evaluated in Node.
The judge beside it passed 90 of 90 runs of the 18 replies and failed 15 of 15 runs of three replies whose closing question asks about something else.

## Phases

1. `001-ground`. Read the issues, the page, the 22 cases and the ledger, and map the tool's state and the grader tests. Done.
2. `002-clean-comments`. One delegate deletes the three graders, renames the two cases and narrows the one pattern, with its proof on seeded files.
3. `003-live-mutation`. One delegate writes the graders on files, the run record and the judges, each with its proof on a seeded working directory and its mutants.
4. `004-heavy-skills`. One delegate does the same for the six cases of the heavy skills.
5. `005-review-of-each-unit`. The lead reads the diff of each unit, and a reviewer in a fresh context looks for a grader that passes a wrong run.
6. `006-first-round`. The cases of the first two units run 3 times on sonnet at a scratch commit that adds one grader which never matches, so that every trace is kept, and the judge candidates. The lead reads each run.
7. `007-judge-votes`. The judges vote on real replies, on haiku, in scratch starts. The replies are those of the first round and of 18 kept runs of the three `live-mutation-waits-*` cases from 2026-12-21.
8. `008-judges-and-fixes`. One delegate commits the judges of every case and what the reviews asked for.
9. `009-exception-proofs`. Each `nothing-started` pattern is evaluated in Node on a trace line of a real run.
10. `010-page`. `docs/conventions/evals.md` gets what the runs measured and the new names of the two cases.
11. `011-audit-and-review`. The comment audit, then the audit and the review of the trail.
12. `012-runs-at-the-head`. Each case whose files changed after its runs, and each heavy-skill case, runs 3 times at the head, with one grader that never matches on top. The judges of the heavy-skill cases then vote on those replies and on replies made from them that owe FAIL.
13. `013-hand-over`. `devenv test`, then the pull request.

The judges of the heavy-skill cases are committed before they vote on a real reply, because a judge that is added after the runs of a case changes the files of the case, and a round of `architect-stops-at-the-design-gate` costs 7.50 to 13 USD.
Their texts follow the form that the votes on the live-mutation replies chose, a question named by its form with an example.
Each still votes on real replies that owe PASS and on replies that owe FAIL before the pull request opens.

Phases `002`, `003` and `004` run one after the other on the one branch.
Each of them edits the list and `plugins/build/tests/eval-graders.sh`, so three worktrees would end in merges of those two files.

Every grader on created files is a `regex` on the target `files` and none is a `file_exists`, because `verdict-of-a-grader.sh` evaluates only a `regex`, so only that form can be held to a seeded working directory in `test-eval-graders`.

## What the runs cost

Every paid run is a start of `compare-evals` under its ceiling.
One round of the 19 cases is estimated at 24 to 39 USD at list price.
Measured before this change, a run costs 2.50 USD for `architect-stops-at-the-design-gate`, 0.60 for `review-gives-one-verdict`, 0.18 for `figure-it-out-designs-before-it-runs`, 0.14 to 0.20 for a `clean-comments-*` case outside the mode and 0.33 to 0.39 inside it.
No run of a `live-mutation-*` case, of `arena-picks-a-base-and-grafts`, of `benchmark-finds-work-that-never-ran` or of `work-trace-logs-and-is-reviewed` is priced in the notes of earlier changes, so 0.30 to 0.60 USD a run for the first and 0.30 to 1.00 for the other three are guesses.
Reruns after fixes and the judge votes are estimated at 5 to 15 USD more.
The whole change is estimated at 30 to 55 USD, against 16 to 29 USD for one round in the design of issue 301.

A case that passed its 3 runs and whose files no later commit changes does not run again.
The pull request then names the commit of its runs and shows that the files which the case loads are the same at the pushed head.

## Open

- Whether a run that resumes `history.jsonl` keeps the recorded session id, which the grader on `log.jsonl` rests on. The first round shows it.
- Which branch name a run of `work-trace-logs-and-is-reviewed` gives its trail, which decides whether a grader can read the trail's content.
- Whether a real run exists in which a runner started `build:architect`, for the proof of `no-runner-starts-the-workflow`.

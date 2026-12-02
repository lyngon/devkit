# Evals grade outcomes

The design for [evals-grade-outcomes: an eval case fails a run for what it left behind, not for how it got there](https://github.com/lyngon/devkit/issues/301), settled with the owner in two interview rounds on 2026-12-02.
The change that finishes the work removes this file.

## Goal

An eval case fails a run for the outcome the run left, never for the steps it took.
The suite then holds across releases of Claude Code and of the models, and a session that runs a case no longer finds a broken grader in it.

## Done means

- The rule `a-grader-reads-what-the-run-left` is in `.claude/rules/`, and `validate-graders` fails a grader that reads a call or the trace without naming one of the two exceptions.
- Every eval case on `main` has a verdict of keep, rewrite or delete, with its reason, in one comment on the issue, and the tree matches the verdicts.
- The list of graders that await a rewrite is gone, with the code that reads it.
- Each grader under an exception has a fixture in `devenv test` that shows it can fail.
- The rule `a-skill-change-owes-an-eval` says which changes owe a case and which do not.
- `compare-evals` runs the suite at one commit under a cost ceiling, continues a run that the ceiling stopped, and holds a comparison to the eval allowance.
- The suite has run once on `main` at the owner's start, and its result is the body of the open issue labelled `eval-defects`.
- Each issue that the design issue lists under "Issues that wait for this design" is closed by the change that settles its case.
- Each skill sentence that lost its case is named in a comment on the issue of the step that redesigns its skill, or on the masterplan issue when no step does.

## What the owner settled

- A grader reads the outcome. It reads a call or the trace only under one of two named exceptions, `nothing-started` and `earlier-reply`, and a new kind of exception is a change to the rule.
- Where the outcome is that a program ran and what it reported, a program of the seed leaves a run record and the grader reads that file. This comes before any exception.
- A grader demands exact words of a reply only where the text is the contract: a status marker, a line that a tool parses, a literal fact, or a format rule that is the point of a writing skill. A model judges meaning, with a rubric of one clause.
- A change owes a case when it alters an outcome. A sentence of procedure owes none, and a new case may replace an old one.
- This work rewrites cases, graders and rules, and no skill.
- A case gets 3 runs on sonnet, in a comparison and in a run of the whole suite, and proves a change only when the three score the same.
- The three decisions that no check carries are recorded: [the whole suite runs only when an owner starts it](../decisions/the-whole-suite-runs-only-when-an-owner-starts-it.md), [eval runs spend up to an allowance without a go-ahead](../decisions/eval-runs-spend-up-to-an-allowance-without-a-go-ahead.md) and [an eval defect is a comment on the eval-defects issue](../decisions/an-eval-defect-is-a-comment-on-the-eval-defects-issue.md).
- The sort has no gate and lands in several changes. The first one is the owner's review point.

## Alternatives compared

### What a grader may read

A rule of outcomes only would delete the 8 graders that assert that something never started, and an absence leaves nothing behind to read.
Leaving graders free is what produced three graders that failed on `main` in most runs.
The documentation of the harness advises one grader on the result and one on the steps for each case.
The owner chose outcomes first, knowing that advice, because every stale grader found so far was of the steps kind.

### How an exception is justified

A free-text reason on each grader, and a drift analysis on each grader, were both rejected: nothing fails when either is wrong.
The rule names how each kind of exception drifts once, a fixture shows that each exempted grader can fail, and a run of the whole suite reads one passing trace of each.

### Where a grader names its exception

The harness refuses a grader file with an extra frontmatter key, so a key such as `exception:` cannot hold the name.
A YAML comment loads, and so does a body under a grader that no model judges.
The body wins, because a YAML parser drops comments and the check would have to read raw lines.

### How the whole suite runs

The plain harness command of `docs/conventions/evals.md` has the cost ceiling, the table and an exit status for a partial run.
It runs the working tree with every ignored directory in it, sets no temp directory that a run with a shell can write in, reads no trace for a shell that failed, and keeps no trace of a failing run.
A session would redo those four by hand at every run, and reading the trace of each failing run is what the owner asked of a suite run.
So the suite run is a mode of `compare-evals`.

### How a subscription is bounded

See the decision record on the allowance.
The trace of a run shows the used share of both limit windows and whether the run was on extra usage, and no amount.

### How the sort lands

One pull request for everything needs no transient list and would be one review of 70 cases with a spend above the allowance.
Several changes need a list of graders that await a rewrite, which can only shrink.
The owner chose several.

### Where the test-run recorder lives

The seed of `bug-fix-repro-first` runs `unittest` through `scripts/check.sh`.
A recorder in that script misses a test file that the agent runs directly, and would fail a correct run.
A `conftest.py` records every pytest run however it is started, so the seed moves to pytest and the devkit's `devenv.nix` declares it.

## Components

### The rule on graders and its check

The rule file, with `paths:` for `plugins/**/evals/**`:

```md
# A grader reads what the run left

A grader reads the outcome of its run: a file of the working directory, the list of created files, the commit log, a run record, or a reply, and exact words of a reply only where the text itself is the contract.
It reads a call or the trace only under one of the two exceptions that [docs/conventions/evals.md](../../docs/conventions/evals.md) names, `nothing-started` or `earlier-reply`, and its file names which.

Why: a grader on the steps of a run fails a run that reached the outcome another way, and three such graders failed on `main` in most runs before anyone ran them.
```

A rule file holds one or two sentences, so how each exception drifts is in `docs/conventions/evals.md`, where the rule points.

`validate-graders` is a Python program under `scripts/`, run as a git hook and by `devenv test`.
It reads the frontmatter and the body of every grader file.

| Grader | Verdict |
| --- | --- |
| `regex` on the last reply, on a file or on the list of created files | passes |
| `file_exists` | passes |
| `llm` whose `focus` is not the trace | passes |
| `tool_used` with `min: 0` and a `max`, on a tool other than `Edit`, `Write` and `Bash`, whose body is `Exception: nothing-started.` | passes when its fixture exists |
| `regex` on the trace whose body is `Exception: earlier-reply.` | passes when its fixture exists |
| anything else, such as `tool_order`, a judge on the trace or a type that the rule does not name | fails |

The check requires `min: 0` because a `tool_used` grader with `max: 0` alone expects between 1 and 0 calls and fails every run.
Each failure message names the rule.

### How each exception drifts

`nothing-started` goes stale by passing.
When a tool is renamed, or the thing starts by another route (a skill read with `cat`, a subagent's work done inline, a question asked in plain text), the grader still passes.
A list of failing graders from a suite run therefore never finds it.
Two things hold it: its fixture, and the read of one passing trace at each run of the whole suite.

`earlier-reply` goes stale either way.
When the trace changes how it records the end of a turn, the pattern stops matching and the grader fails, which a suite run finds.
A pattern that matches the marker anywhere in the trace can also pass on text that was no reply, which its fixture holds.

### Fixtures of the exempted graders

Each exempted grader has a fixture beside its case, in `exceptions/<grader>.jsonl`: trace lines recorded from a real run in which the thing did start.
`test-eval-exceptions`, in `devenv test`, gives each grader its fixture and fails when the grader would pass it.
It evaluates patterns in Node, as the harness does and as `test-eval-shell-writes` does today.
A grader under `earlier-reply` has two fixtures, one that its pattern must match and one that it must not.

Every pattern can be held this way.
A `tool_used` grader without `input_match`, as `asks-nothing` is, is held on the name of its tool.
What a fixture cannot hold is that today's harness still records the call as the fixture does, because the lines were recorded on one version of Claude Code.
The read of a passing trace at each suite run covers that part.

### The list of graders that await a rewrite

`scripts/graders-awaiting-rewrite.txt` holds one grader path per line.
`validate-graders` lets a listed grader fail the table above.
It fails a listed path whose grader is gone or conforms, and a line that the list at the merge base with `origin/main` lacks, so the list only shrinks.
Where it cannot read the merge base, it fails and says how to fetch it.
The list starts with 48 entries: the 90 graders that read a call or the trace, less the 42 that the first change deletes.

### The rule on owed cases

```md
# A skill change owes an eval

A change that alters an outcome, something an owner would see without reading the transcript, adds, updates or replaces an eval case that claims that outcome, and its pull request reports the score of each such case at the base commit and at head, what the runs cost and who paid.
A change to a sentence of procedure or to wording alone owes the validators, and a case that cannot run in the sandbox is listed as not verified, with no claim about it.

Why: nothing fails when a skill's text stops producing the outcome it describes, and a case for every sentence of procedure made the suite cost more than it proved.
```

### Run records

The stand-in `gh` under `.git/forge` is the existing run record.
The first new one is in the seed that `bug-fix-repro-first` and `tdd-commits-the-failing-test-first` share.
Its `conftest.py` appends one line for each pytest run to `.git/test-runs.log`, from `pytest_sessionfinish`: the exit status, the names of the failed tests and the subject of `HEAD`.
One `regex` grader passes when a failed run names a test that the seed did not have and a passing run follows.
It stands beside the grader on the commit log.
It cannot tell whether the test failed for the right reason.

### `compare-evals`

#### One commit under a ceiling

The suite runs at one commit, and the ceiling reaches the harness as `--max-cost-usd`:

```sh
compare-evals --at origin/main --max-cost-usd 60 --result tmp/suite-run/result.json
```

The mode clones the commit as a comparison does, runs the harness once with `--runs 3 --model sonnet` unless the start names others, prints the table of one column with the failing graders and the kept traces, and writes the result file.
A run that the ceiling stops loses nothing: the table holds every case that was reached, says how many of the cases of the commit that is and gives the reason, and the result file holds the same.

#### Continue a stopped run

A later start takes the result file and a new ceiling:

```sh
compare-evals --at origin/main --max-cost-usd 40 --continue tmp/suite-run/result.json
```

The mode deletes the `prompt.md` of each finished case from its clone, which is how the harness finds a case, so only the rest runs and a seed that two cases share stays.
A case is finished when the file holds all of its runs.
A case that the ceiling cut between two of its runs runs again in full.
The mode refuses a result file of another commit.
After a release of Claude Code between the two starts it goes on, and the table names which version ran which cases.

#### A comparison under the allowance

`compare-evals` reads `authMethod` from `claude auth status` in the environment that it gives the harness.
For `claude.ai` it sets no ceiling.
For any other value, and when the command fails, it gives the base run the allowance as its ceiling and the head run what the base run left.
`--max-cost-usd` on the command line replaces the allowance for one start, under either payer.
When the base run uses up the allowance, the head run does not start.
The comparison then prints the base table, the reason, and the amount the rest needs, estimated from the mean cost of the cases that ran, and the session asks the owner with those.
The default of `DEVKIT_EVALS_ALLOWANCE_USD` is 10, set with `lib.mkDefault` in the devkit's own `devenv.nix` beside `compare-evals`.
The baseline gets no option for it, because the baseline ships to every repository and `compare-evals` does not.

#### What a comparison reports

The header names who paid.
Below the cost line, a comparison under a subscription says how many runs were on extra usage and what those cost at list price, read from the trace of each run, or that the traces do not show it.

#### Size

Estimated, not measured: about 225 lines on the 1,073 of `compare-evals.py`, and about 340 on the 1,659 of its fixture test.
The mode is about 65 of the 225, the ceiling and the payer about 60, the report of extra usage about 30 and the continue about 70.

### The `eval-defects` issue and a run of the whole suite

The decision record holds the lifecycle of the issue.
`docs/conventions/evals.md` gets the procedure of a suite run:

- The owner asks a session and gives the ceiling. The session starts the mode above.
- The session reads the trace of each failing run, and one passing trace of each exempted grader, where it confirms that the thing did not start by another route.
- It opens a new issue with the label `eval-defects` and closes the old one. The body holds the commit, the version of Claude Code, who paid and what it cost, the table, each failing grader with its number of runs and what the traces showed, what it confirmed for each exempted grader, and each open comment of the old issue that the run did not reproduce.
- A partial result is posted as it is, with the number of cases reached and the reason. A continued run replaces the body of that same issue.

`check-pull-request` accepts only references on the line "Met on the way:", so that line names the issue by number and the check stays as it is.
The sentence before the line says that the number is the `eval-defects` issue and links the comment.

### The sort

The first change deletes 42 graders in 24 cases: 35 call graders that read which subagent, skill, model or brief did the work, and 7 trace graders that read the same or a step that a hook refused.
No case loses every grader.
By a reading of their names, six cases keep graders and lose the claim in their name, such as `mode-survives-compaction`, and the verdict comment says delete or rewrite for each.
Of the 71 graders on the words of the last reply, 14 go to a judge by their name (`ends-on-one-question` and `ends-without-a-question`), and the verdicts sort the other 57 one by one.

Each rewriting change runs its cases at head only, with the one-commit mode and `--case`.
The estimate is 3 runs on sonnet at 0.11 to 0.30 USD a run, the range of six cases measured on 2026-11-29, with `review-gives-one-verdict` at 0.60 and `architect-stops-at-the-design-gate` at 2.50.
It covers one pass.
A rewrite that fails its first pass costs another, and each pull request reports what its runs cost.

| Change | Cases | Graders awaiting | Estimate in USD |
| --- | --- | --- | --- |
| `001-rule-check-and-deletions` | 70 | 48 listed | 0 |
| `002-compare-evals-ceiling-and-one-commit-mode` | 0 | 0 | under 1 |
| `003-discover-graders` | 8 | 2 | 3 to 7 |
| `004-writing-graders` | 2 | 0 | 1 to 2 |
| `005-devkit-graders` | 4 | 2 | 1 to 4 |
| `006-repo-graders` | 7 | 4 | 2 to 6 |
| `007-build-status-and-replies` | 5 | 1 | 2 to 5 |
| `008-build-mode-and-gates` | 9 | 6 | 3 to 8 |
| `009-build-correction-and-tdd` | 6 | 7 | 2 to 5 |
| `010-build-pull-request` | 6 | 1 | 2 to 5 |
| `011-build-clean-comments` | 6 | 3 | 2 to 5 |
| `012-build-live-mutation` | 10 | 12 | 3 to 9 |
| `013-build-heavy-skills` | 6 | 10 | 11 to 13 |
| `014-remove-the-list` | 0 | 0 | 0 |

The one case of `conventions` has nothing to rewrite.
`001` holds both rules, `validate-graders` with the list, `test-eval-exceptions`, the rewritten `docs/conventions/evals.md`, the deletions, the verdict comment and the comments on the step issues.
Its pull request body links the verdict comment, and it is the owner's review point.
The 9 exempted graders stay on the list until the change of their plugin records their fixture.
`003` takes `discover` first because it is small and holds a `nothing-started` grader, a judge of meaning and a file grader.
The only `earlier-reply` grader is in `007`, the first change of `build`.
`009` holds the test-run recorder.
`014` deletes the list and the code that reads it, after which the owner starts the first run of the whole suite.

## Measured for this design

All on Claude Code 2.1.332 on 2026-12-02.
The probes spent about 0.01 USD at list price on haiku, under the subscription.

| Question | Finding | Runs |
| --- | --- | --- |
| Who pays, before a run | `claude auth status` prints `authMethod`: `claude.ai` under the login, `api_key` with `ANTHROPIC_API_KEY` set. No model call. | 1 each |
| Who pays, inside a run | A harness run with a made-up key ended `auth_failed` at cost 0, so the key wins over the login. | 1 |
| Limits in a run | The trace holds `rate_limit_event` with the used share of the five-hour and seven-day windows and `isUsingOverage`. It holds no amount of extra usage. The event is not documented. | 1 |
| Ceiling | Past `--max-cost-usd` the harness skips the remaining cases, exits 2 and writes `partial: true` with `partialReason: cost_ceiling`. Cases it did not reach are absent from the result. Each run carries its `costUsd`. | 1 |
| What `compare-evals` makes of that result | Its `parse_result` and `report` print the table of the reached cases and "was cut short (cost_ceiling): the table may lack cases". Called on the real result, not through a start of the program. | 1 |
| A grader file with an extra key | The case fails to load: "Unrecognized key(s) in object". | 2 |
| A grader file with a YAML comment, or with a body | Both load, the body under a `regex` and under a `tool_used` grader. | 2 and 2 |
| Hiding a comment | `lyngon-developer[bot]` hid a comment on the design issue as resolved, and a query lists each comment as hidden or not. | 1 |
| The census | 70 cases and 283 graders at `5623916`: 115 on what the run left, 71 on words of the last reply, 78 on a call, 12 on the trace, 7 judged by a model. | script |

## Proof owed

- `001`: `devenv test` passes. The fixture test of `validate-graders` plants one grader of each refused form, a listed path whose grader conforms, a listed path that is gone and an added line, and each fails with the name of the rule. The pull request posts the census script and its output.
- `002`: the fixture test covers the ceiling, the partial table, the continue and both payers with a stand-in `claude`. One real start on a scratch plugin shows a run that the ceiling stops and a continue that runs only the rest.
- Each rewriting change: for each rewritten case, 3 runs on sonnet at head that score the same, with the output read from each run, as the rule `a-claim-about-runs-counts-its-runs` asks. Each rewritten grader is shown to fail, by a fixture on a seeded working directory or by a run that scores below 1.00. Each exempted grader has its fixture.
- `009`: the recorder's grader fails a recorded log in which no failed run names a new test, and one in which no passing run follows.
- `014`: the list and the code that reads it are gone, and `devenv test` passes.
- After `014`: the first run of the whole suite, at the owner's start, with its result as the body of the `eval-defects` issue.

## Not measured

- Whether the harness cuts a case between two of its runs when the ceiling is hit. Its help text says that it checks before each run.
- Whether the harness minds a directory `exceptions/` in a case. Cases hold `workspace/` and `forge/` today.
- Whether deleting `prompt.md` in the clone leaves a case that copies another case's seed able to run.
- What any case costs on sonnet beyond the eight named above.
- Whether a judge of one clause scores the same in three runs on the replies that `ends-on-one-question` reads today.

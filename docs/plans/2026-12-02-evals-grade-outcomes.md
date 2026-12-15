# Evals grade outcomes

The design for [evals-grade-outcomes: an eval case fails a run for what it left behind, not for how it got there](https://github.com/lyngon/devkit/issues/301), settled with the owner in two interview rounds and two design reviews on 2026-12-02.
The change that finishes the work removes this file.

## Goal

An eval case fails a run for the outcome the run left, never for the steps it took.
The suite then holds across releases of Claude Code and of the models, and a session that runs a case no longer finds a broken grader in it.

## Done means

- The rule `a-grader-reads-what-the-run-left` is in `.claude/rules/`, and `validate-graders` fails a grader that reads a call or the trace without naming one of the three exceptions.
- Every eval case on `main` has a verdict of keep, rewrite or delete, with its reason, in one comment on the issue, and the tree matches the verdicts.
- The list of graders that await a rewrite is gone, with the code that reads it.
- The rule `a-skill-change-owes-an-eval` says which changes owe a case and which do not.
- `compare-evals` runs the cases of one commit, all of them or those of one plugin, and every start of it runs under a cost ceiling.
- The suite has run once on `main` at the owner's start, and its result is the body of the open issue labelled `eval-defects`.
- Each issue that the design issue lists under "Issues that wait for this design" is closed by the change that settles its case.
- Each skill sentence that lost its case is named in a comment on the issue of the step that redesigns its skill, or on the masterplan issue when no step does.

## What the owner settled

- A grader reads the outcome. It reads a call or the trace only under one of three named exceptions, `nothing-started`, `earlier-reply` and `file-read`, and a new kind of exception is a change to the rule. The owner ordered the third in the review of pull request 363 on 2026-12-15, as a named exception to the rule on traces under which `mode-lost-is-reread` grades that the session read the mode's file. That pull request chose the name `file-read` and the form of the exception.
- Where the outcome is that a program ran and what it reported, a program of the seed leaves a run record and the grader reads that file. This comes before any exception.
- A grader demands exact words of a reply only where the text is the contract: a status marker, a line that a tool parses, a literal fact, or a format rule that is the point of a writing skill. A model judges meaning, with a rubric of one clause.
- A change owes a case when it alters an outcome. A sentence of procedure owes none, and a new case may replace an old one.
- This work rewrites cases, graders and rules, and no skill.
- A case gets 3 runs on sonnet, in a comparison and in a run of the whole suite, and proves a change only when the three score the same.
- Every start of `compare-evals` runs under a cost ceiling, 25 USD unless the start names another, and a start with an API key in its environment has to name its own.
- Two decisions that no check carries are recorded and land with the first change: [the whole suite runs only when an owner starts it](../decisions/the-whole-suite-runs-only-when-an-owner-starts-it.md) and [an eval defect is a comment on the eval-defects issue](../decisions/an-eval-defect-is-a-comment-on-the-eval-defects-issue.md).
- A third, that eval runs need no go-ahead below the ceiling of their start, lands with `002`, so that `main` never says what `compare-evals` does not yet do. Its text is under "The decision record that `002` writes".
- The sort has no gate and lands in six changes. The first one is the owner's review point.

## Alternatives compared

### What a grader may read

A rule of outcomes only would delete the 8 graders that assert that something never started, and an absence leaves nothing behind to read.
Leaving graders free is what produced three graders that failed on `main` in most runs.
The documentation of the harness advises one grader on the result and one on the steps for each case.
The owner chose outcomes first, knowing that advice, because every stale grader found so far was of the steps kind.

### How an exception is justified

A free-text reason on each grader, and a drift analysis on each grader, were both rejected: nothing fails when either is wrong.
A kept fixture for each exempted grader was cut in the review.
A fixture is trace lines of one version of Claude Code, and a `nothing-started` grader goes stale when the thing starts by another route or under another name, which a frozen trace cannot show.
So a kept fixture guards a mistyped pattern, which a proof in the pull request catches when the pattern is written.
The one `earlier-reply` grader keeps two fixtures, because a wrong pass is likely there: its pattern can match the marker in text that was no reply.

### Where a grader names its exception

The harness refuses a grader file with an extra frontmatter key, so a key such as `exception:` cannot hold the name.
A YAML comment loads, and so does a body under a grader that no model judges.
The body wins, because a YAML parser drops comments and the check would have to read raw lines.

### What `compare-evals` gains

The review named the growth of this program, from 242 to 1,073 lines, as the main cost of the apparatus, so each addition has to serve a case that exists.
Three parts of the first design do not, and are out:

- A continue of a run that the ceiling stopped. It serves a run that the owner starts a few times a year, and it rested on deleting files in a clone, which no run had measured. A suite run by plugin bounds what a stop costs.
- A detection of who pays, with an allowance from an environment variable. Development of the devkit runs on subscriptions, and the one case that costs money unseen, a key in the environment, is refused by the name of its variable.
- A report of extra usage. It reads an event of the trace that Claude Code does not document.

A tag with the name of its plugin in each of the 70 cases would select the cases of one plugin, and was cut in the second review.
The path of a case already names its plugin, and a second place for the name can drift.
The harness refuses the directory of a plugin as its target, because a case loads every plugin through a path above that directory.
It does take the directory of a plugin's cases as its eval directory, with the root as the target, which changes no case.

The plain harness command of `docs/conventions/evals.md` cannot replace the one-commit mode.
It runs the working tree with every ignored directory in it, sets no temp directory that a run with a shell can write in, reads no trace for a shell that failed, and keeps no trace of a failing run.
A session would redo those four by hand at every run.

### What bounds a start

The first design left a start under a subscription without a ceiling, with the monthly cap on extra usage as the guard.
That cap shows after the usage is spent, and most future work has no design and no estimate that could warn before.
So every start has a ceiling without any input from the owner.
The ceiling counts list price, so it bounds real cost only indirectly, and it bounds one start, not the number of starts.
The owner accepts both limits.

### How the list is kept from growing

A check against the list at the merge base with `origin/main` was cut in the review.
The list lives for six pull requests, an added line shows at once in the diff of a file with one path per line, and the check would fail on its own wherever the history is shallow.

### How the sort lands

One pull request for everything needs no transient list and would be one review of 70 cases.
Fourteen changes, one per plugin and per skill family of `build`, cost the owner fourteen reviews of graders that are hard to judge by reading.
The owner chose six.

### Whether a recorder shows that a test failed first

A `conftest.py` in the shared seed of the two test-first cases would have recorded each test run, so that a grader could require a failed run of the new test before the fix.
Six runs measured what it would guard: in 6 of 6 the agent ran its new test and saw it fail before it wrote the fix.
It guards nothing that a run has shown, so it is not built, the seed stays on `unittest`, and the grader on the commit log carries the order.

## Components

### The rule on graders and its check

The rule file, with `paths:` for `plugins/**/evals/**`:

```md
# A grader reads what the run left

A grader reads the outcome of its run: a file of the working directory, the list of created files, the commit log, a run record, or a reply, and exact words of a reply only where the text itself is the contract.
It reads a call or the trace only under one of the three exceptions that [docs/conventions/evals.md](../../docs/conventions/evals.md) names, `nothing-started`, `earlier-reply` or `file-read`, and its file names which.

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
| `tool_used` with `min: 0` and a `max`, on a tool other than `Edit`, `Write` and `Bash`, whose body is `Exception: nothing-started.` | passes |
| `regex` on the trace whose body is `Exception: earlier-reply.` | passes |
| `tool_used` on `Read` with an `input_match` and without `min` and `max`, whose body is `Exception: file-read.` | passes |
| anything else, such as `tool_order`, a judge on the trace or a type that the rule does not name | fails |

The check requires `min: 0` because a `tool_used` grader with `max: 0` alone expects between 1 and 0 calls and fails every run.
Each failure message names the rule.

### How each exception drifts

`nothing-started` goes stale by passing.
When a tool or a skill is renamed, or the thing starts by another route (a skill read with `cat`, a subagent's work done inline, a question asked in plain text), the grader still passes.
A list of failing graders from a suite run therefore never finds it.
One standing guard holds it: at each run of the whole suite, the session reads one passing trace of each such grader and confirms that the thing did not start by another route.

`earlier-reply` goes stale either way.
When the trace changes how it records the end of a turn, the pattern stops matching and the grader fails, which a suite run finds.
Its pattern can also pass on text that was no reply, which its two fixtures hold.

`file-read` goes stale either way too.
When the file moves or gets another name, the pattern stops matching and the grader fails, which a suite run finds.
It can also pass a run in which the lead did not read the file, because it counts the read of a subagent and a read that failed, so `mode-lost-is-reread` runs without the `Agent` tool.
In that case the recorded summary orders the read, so a pass does not show that the standing instructions still hold their sentence on a lost mode, and `docs/conventions/evals.md` holds what the arms of the case measured.

### Proof that an exempted grader can fail

Each `nothing-started` grader is shown to fail once, in the pull request that brings it under the rule: its pattern, evaluated in Node as the harness does, against a trace line recorded from a real run in which the thing did start.
The pull request quotes the line and the verdict.
A pull request that later changes the pattern owes the same proof again.

The one `earlier-reply` grader, `a-turn-ends-still-running`, has two fixtures of recorded trace lines: one that its pattern must match, and one with the marker in text that was no reply, which it must not match.
They live in the existing grader test of the `build` plugin, whose Node function already reads a `regex` grader against a trace file.
That test is renamed from `test-eval-shell-writes` to `test-eval-graders`, since it then holds more than shell writes.

Each `file-read` grader is shown to fail once, in the pull request that brings it under the rule, in a real run in which the session did not read the file.
The proof is the line of the grader in the output of that run, or the grader evaluated in Node, as the harness does, against its trace.
For a case that resumes a recorded session, that run resumes the recording too, with the text that tells the session to read the file taken out.
The pull request also says in how many of the runs that it reports the session itself made a matching call that worked.

### The list of graders that await a rewrite

`scripts/graders-awaiting-rewrite.txt` holds one grader path per line.
`validate-graders` lets a listed grader fail the table above, and fails a listed path whose grader is gone or conforms.
Nothing checks that the list only shrinks: a reviewer sees an added line in the diff.
The list starts with 48 entries: the 90 graders that read a call or the trace, less the 42 that the first change deletes.
The 9 exempted graders are on it until the change of their plugin gives each its body line and its proof.

### The rule on owed cases

```md
# A skill change owes an eval

A change that alters an outcome, something an owner would see without reading the transcript, adds, updates or replaces an eval case that claims that outcome, and its pull request reports the score of each such case at the base commit and at head and what the runs cost.
A change to a sentence of procedure or to wording alone owes the validators, and a case that cannot run in the sandbox is listed as not verified, with no claim about it.

Why: nothing fails when a skill's text stops producing the outcome it describes, and a case for every sentence of procedure made the suite cost more than it proved.
```

### Run records

The stand-in `gh` under `.git/forge` is the existing run record.
The sort turns the graders that read the call of a program into graders on a file: on a run record where a program of the seed can keep one, and on the state that a plugin's own program already leaves, as the live-mutation tool does.
A grader for which neither exists is deleted, and its claim is listed as not verified.

### `compare-evals`

#### One commit

The cases of one commit run without a base:

```sh
compare-evals --at origin/main --max-cost-usd 60
```

The mode clones the commit as a comparison does, runs the harness once with `--runs 3 --model sonnet` unless the start names others, and prints the table of one column, the failing graders and where the trace of each failing run is kept.
`--case` narrows it to the cases that a name pattern matches, as in a comparison.

#### One plugin

`--case` takes one pattern with `*` on the name of a case, and no list of names, so it cannot select the cases of a plugin.
`--plugin` does, by handing the harness the directory of that plugin's cases as its eval directory:

```sh
compare-evals --at origin/main --plugin discover
```

With `--case` it selects the cases of the plugin that the pattern matches.
A start takes one plugin, so a change that covers four plugins takes four starts.
The help of the harness calls the value of its option a directory name, and this is a path.
If a later harness refuses a path, a tag in each case is the fallback, which is measured to work.

#### The ceiling

Every start runs under a cost ceiling, which reaches the harness as `--max-cost-usd`.
The default is 25 USD, a named constant at the top of `compare-evals.py`, and `--max-cost-usd` on the command line names another for one start.
The ceiling bounds the whole start.
In a comparison the base run gets it and the head run gets what the base run left.
When the base run uses it up, the head run does not start: the comparison prints the base table, the reason, and the amount the rest needs, estimated from the mean cost of the cases that ran.
When a ceiling is hit, in either kind of start, the session shows what ran and asks the owner.
A stopped start loses nothing that ran: the table holds every case that was reached, with the reason.
It has no continue, so a start under a higher ceiling pays for those cases again, and a change whose estimate is above 25 USD names its own ceiling in its issue.

The default fits the costs measured so far.
A comparison is 6 runs for each case, so an ordinary case costs 0.7 to 2.0 USD and about 12 of them pass at the top of the measured range.
`architect-stops-at-the-design-gate` alone costs about 15 USD and passes.
The whole suite does not.

#### A key in the environment

`compare-evals` refuses a start while `ANTHROPIC_API_KEY` is set, unless the start names its ceiling with `--max-cost-usd`, and its message says why.
Such a key pays for a run in place of the subscription login, and the run says nothing about it.
The program reads the variable only.
Another payer, such as a switch to Bedrock or a key helper in the settings, is not noticed.

#### The decision record that `002` writes

`002` writes this record as `docs/decisions/eval-runs-need-no-go-ahead-below-the-ceiling-of-their-start.md`:

```md
# Eval runs need no go-ahead below the ceiling of their start

The standing instructions ask before any spending, so a pull request merged without the runs it owed, since each run waited for the owner.
Eval runs are Claude usage that the owner allowed in advance, up to the cost ceiling of each start: every start of `compare-evals` has one, 25 USD at list price unless the start names another, and a session starts the runs that its change owes without asking.
When a ceiling is hit, the session shows what ran and asks, and a change whose estimate is above the default names its own ceiling in its issue, which counts once the owner has approved the issue.

## Considered options

- No ceiling under a subscription, with the monthly cap on extra usage of the account as the guard. The cap shows after the usage is spent, and most work has no estimate that could warn before.
- A detection of who pays, with an allowance from an environment variable. Development of the devkit runs on subscriptions, and the one case that costs money unseen is refused by the name of its variable.
- A watcher that ends the runs once those on extra usage pass an amount, or a report of that usage. Both rest on an event of the trace that Claude Code does not document.

## Consequences

- The ceiling counts list price, so under a subscription it bounds real cost only indirectly, and it bounds one start, not the number of starts.
- An `ANTHROPIC_API_KEY` in the environment pays for a run in place of the subscription login, and the run says nothing about it. So a start with that variable set names its own ceiling, and the default does not count.
- A cost ceiling that the owner gives with a start is the go-ahead up to that ceiling.
- Spending that is not Claude usage always waits for the owner's go-ahead.
- A pull request reports what its runs cost at list price.

Enforced by: compare-evals and judgment
```

#### Size

Estimated, not measured: about 112 lines on the 1,073 of `compare-evals.py`, and about 170 on the 1,659 of its fixture test.
The mode is about 65 of the 112, the ceiling with its default about 33, the plugin option about 8 and the refusal about 6.

### The `eval-defects` issue and a run of the whole suite

The decision record holds the lifecycle of the issue.
The first change creates the label `eval-defects` and opens the first issue that carries it, so that a session has somewhere to comment during the sort.
`docs/conventions/evals.md` gets the procedure of a suite run:

- The owner asks a session and gives the ceiling. The session starts the suite one plugin at a time with `--plugin`, each start under what the ceiling has left, so that a stop costs at most the cases of one plugin again. `build` can be cut further with `--case`, by the prefix that a skill family shares.
- The session reads the trace of each failing run, and one passing trace of each `nothing-started` grader.
- It opens a new issue with the label `eval-defects` and closes the old one. The body holds the commit, the version of Claude Code, what the runs cost, the table of each start, each failing grader with its number of runs and what the traces showed, what it confirmed for each `nothing-started` grader, and each open comment of the old issue that the run did not reproduce.
- When the ceiling stops a start, the session posts what ran, with the number of cases reached and the reason, and asks. With a new ceiling it starts the stopped plugin again and then the rest, and replaces the body of that same issue.

`check-pull-request` accepts only references on the line "Met on the way:", so that line names the issue by number and the check stays as it is.
The sentence before the line says that the number is the `eval-defects` issue and links the comment.

### The sort

The first change deletes 42 graders in 24 cases: 35 call graders that read which subagent, skill, model or brief did the work, and 7 trace graders that read the same or a step that a hook refused.
No case loses every grader.
By a reading of their names, six cases keep graders and lose the claim in their name, such as `mode-survives-compaction`, and the verdict comment says delete or rewrite for each.
Of the 71 graders on the words of the last reply, 14 go to a judge by their name (`ends-on-one-question` and `ends-without-a-question`), and the verdicts sort the other 57 one by one.

The verdict comment is the owner's review point, so it opens with the verdicts that need judgment.
First come the cases to delete, each with the outcome that no case guards afterwards, or with the note that it guarded a procedure and no outcome.
Then come the six cases that keep graders and lose the claim in their name, and then the rewrites and the keeps.

The grader `failing-test-committed-before-the-fix` reads the log of `HEAD` from its start, so it failed a run whose branch ended with the test before the fix: `git add -A` had failed on a device of the sandbox, the next commit held both, and the agent split it.
The change that holds the two test-first cases makes the grader read the end of the log, and their prompts tell the agent to stage by path, as `docs/conventions/evals.md` asks.

## The changes

Each change is a sub-issue of the design issue, with the goal and the done check below.
A rewriting change runs its cases at head only, with the one-commit mode.
Each start takes one plugin, or the cases of `build` that one name pattern matches, and by the estimates no start of this plan reaches the default ceiling.
Its estimate is 3 runs on sonnet at 0.11 to 0.33 USD a run, the range of eight cases measured on 2026-11-29 and 2026-12-02, with `review-gives-one-verdict` at 0.60 and `architect-stops-at-the-design-gate` at 2.50.
It covers one pass: a rewrite that fails its first pass costs another, and each pull request reports what its runs cost.
One pass of all three rewriting changes is about 32 to 76 USD.

| Change | Cases | Graders awaiting | Estimate in USD | Waits for |
| --- | --- | --- | --- | --- |
| `001-rule-check-and-deletions` | 70 | 48 listed | 0 | nothing |
| `002-compare-evals-one-commit-mode-and-ceiling` | 0 | 0 | under 1 | `001` |
| `003-small-plugins-graders` | 21 | 8 | 7 to 21 | `001`, `002` |
| `004-build-graders-replies-mode-correction-pull-request` | 26 | 15 | 9 to 26 | `001`, `002`, `003` |
| `005-build-graders-clean-comments-live-mutation-heavy-skills` | 22 | 25 | 16 to 29 | `001`, `002`, `003`, `004` |
| `006-remove-the-list` | 0 | 0 | 0 | `001`, `003`, `004`, `005` |

Every change waits for `001`, every rewriting change for `002`, the two of `build` for `003`, and `006` for all three rewriting changes.
`005` also waits for `004`, because the cases of `build:live-mutation` run the stand-in `gh` of a case of `build:pull-request`.
The one case of `conventions` has nothing to rewrite.

### `001-rule-check-and-deletions`

Goal: both rules bind, `validate-graders` holds every grader to the rule or to the list, and no grader reads which subagent, skill, model or brief did the work.

Done check:

- `devenv test` passes with `validate-graders` in it, and its fixture test fails one planted grader of each refused form, a listed path whose grader conforms and a listed path that is gone, each with the name of the rule.
- One comment on the design issue holds a verdict of keep, rewrite or delete with a reason for each of the 70 cases, in the order that "The sort" gives, and the pull request body links it. This is the owner's review point.
- The 42 graders are deleted, with each case whose verdict is delete.
- `docs/conventions/evals.md` holds the two exceptions with how each drifts, and no advice to grade a call.
- Each skill sentence that lost its case is named in a comment on the issue of its step, or on the masterplan issue.
- The label `eval-defects` exists and one open issue carries it. Its body says that no run of the whole suite has happened yet, and the eval defect that is a comment on the design issue today is its first comment.
- The change makes no model call.

### `002-compare-evals-one-commit-mode-and-ceiling`

Goal: a session runs the cases of one commit, all of them or those of one plugin, and every start has a cost ceiling.

Done check:

- The fixture test of `compare-evals` covers the one-commit mode, the plugin option, the default ceiling and a named one in both kinds of start, the base run that uses the ceiling up, and the refusal under `ANTHROPIC_API_KEY`, through a stand-in `claude` that prints lines copied from a real run.
- The decision record on the ceiling is in `docs/decisions/`, with the text that this file gives.
- `docs/conventions/evals.md` describes the one-commit mode, the plugin option, the ceiling and the procedure of a suite run.
- One real start on a scratch plugin shows a run that the ceiling stops, and its table.

### `003-small-plugins-graders`

Goal: every grader of `discover`, `writing`, `devkit` and `repo` reads an outcome or names its exception.

Done check:

- No grader of the four plugins is on the list, and the tree matches their verdicts.
- Each rewritten case scores the same in 3 runs on sonnet at head, with the output read from each run.
- Each rewritten grader is shown to fail once: on a seeded working directory, or in a run that scores below 1.00.
- The `nothing-started` grader of `how-explains-a-flow` has its body line and its proof.

### `004-build-graders-replies-mode-correction-pull-request`

Goal: the same for the cases of `build` on the status marker and replies, the mode and its gates, `build:correction`, the two test-first cases and `build:pull-request`.

Done check:

- As for `003`, for these 26 cases and their exempted graders.
- `a-turn-ends-still-running` has its two fixtures in `test-eval-graders`.
- `failing-test-committed-before-the-fix` passes the recorded log of the run that it failed on 2026-12-02 and fails a log whose branch ends with the fix before the test. The prompts of both cases say to stage by path.

### `005-build-graders-clean-comments-live-mutation-heavy-skills`

Goal: the same for the cases of `build:clean-comments`, `build:live-mutation` and the six heavy skills.

Done check:

- As for `003`, for these 22 cases and their exempted graders.
- The list is empty.

### `006-remove-the-list`

Goal: nothing awaits a rewrite, and nothing can.

Done check:

- `scripts/graders-awaiting-rewrite.txt` and the code that reads it are gone, and `devenv test` passes.
- This file is removed.

After it, the owner starts the first run of the whole suite, and the design issue closes when the result is the body of the `eval-defects` issue.

## Measured for this design

All on Claude Code 2.1.332 on 2026-12-02.
The probes spent about 0.06 USD at list price on haiku and 1.38 USD on sonnet, under the subscription.

| Question | Finding | Runs |
| --- | --- | --- |
| Does the agent see its new test fail before the fix | In 3 of 3 runs of `bug-fix-repro-first` and 3 of 3 of `tdd-commits-the-failing-test-first` it ran the new test and saw it fail before it wrote the fix. In one of the six the kept output shows 1 of 3 tests failing and not its name. | 6 |
| How the agent starts its tests | Through `scripts/check.sh` in 6 of 6, never through pytest or `unittest` directly. | 6 |
| The grader on the commit log | It failed 1 of 3 runs of `tdd-commits-the-failing-test-first`, a run whose branch ended with the test before the fix. | 3 |
| `--case` | One pattern with `*` on the name. Braces, a character class, a comma list and a path select nothing, and the option given twice keeps the last. | 1 each |
| A plugin directory as the target | The case fails to load: its `plugins` entry resolves outside the target. | 2 |
| `--eval-dir` | With the root as the target and the directory of a plugin's cases as the eval directory, a pattern that names one case of `discover` and one of `repo` ran only the plugin's own case. | 1 each |
| `--tag` | One tag selected its 2 cases, two tags all 3, and a tag with `--case` the 1 that matched both. | 1 each |
| Ceiling | Past `--max-cost-usd` the harness skips the remaining cases, exits 2 and writes `partial: true` with `partialReason: cost_ceiling`. Cases it did not reach are absent from the result. Each run carries its `costUsd`. | 1 |
| What `compare-evals` makes of that result | Its `parse_result` and `report` print the table of the reached cases and "was cut short (cost_ceiling): the table may lack cases". Called on the real result, not through a start of the program. | 1 |
| A grader file with an extra key | The case fails to load: "Unrecognized key(s) in object". | 2 |
| A grader file with a YAML comment, or with a body | Both load, the body under a `regex` and under a `tool_used` grader. | 2 and 2 |
| Who pays inside a run | A harness run with a made-up `ANTHROPIC_API_KEY` ended `auth_failed` at cost 0, so a key in the environment wins over the login. | 1 |
| Limits in a run | The trace holds an event with the used share of both limit windows and whether the run was on extra usage, and no amount. Claude Code does not document the event. | 1 |
| Hiding a comment | `lyngon-developer[bot]` hid a comment on the design issue as resolved, and a query lists each comment as hidden or not. | 1 |
| The census | 70 cases and 283 graders at `5623916`: 115 on what the run left, 71 on words of the last reply, 78 on a call, 12 on the trace, 7 judged by a model. | script |

## Proof owed

Each change owes its done check.
Beyond those:

- `001`: the pull request posts the census script and its output.
- Each rewriting change: what a run did is said with the number of runs and from output read in each, as the rule `a-claim-about-runs-counts-its-runs` asks.
- After `006`: the first run of the whole suite, at the owner's start.

## Not measured

- Whether the harness cuts a case between two of its runs when the ceiling is hit. Its help text says that it checks before each run.
- Whether a later harness takes a path as its eval directory. Its help calls the value a directory name.
- What any case costs on sonnet beyond the ten named above.
- Whether a judge of one clause scores the same in three runs on the replies that `ends-on-one-question` reads today.
- Whether the six runs on the test-first cases say anything about another model or a larger bug. They used sonnet, one small bug and a prompt that names `scripts/check.sh`.

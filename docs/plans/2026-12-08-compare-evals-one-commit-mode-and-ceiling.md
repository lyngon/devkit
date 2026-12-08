# The shape of a start of compare-evals

The design sketch for [002-compare-evals-one-commit-mode-and-ceiling](https://github.com/lyngon/devkit/issues/309).
What the program does is settled in [the design of issue 301](2026-12-02-evals-grade-outcomes.md), section "`compare-evals`".
This file holds the data shape inside `scripts/compare-evals.py` and the calls that the settled text left open.
The change that finishes issue 309 removes this file.

## Problem

`compare-evals` gains a start of one commit (`--at`), a narrowing to one plugin (`--plugin`), a cost ceiling on every start (`--max-cost-usd`, 25 USD by default) and a refusal while `ANTHROPIC_API_KEY` is set.
`compare()` is written for exactly two runs of the harness.
It names `base` and `head` as literals thirteen times, assembles what a run said by hand five times, and writes out each of its five endings on its own.
A start of one commit and a head run that never starts would each add an ending to it.
The owner named the growth of this program, from 242 to 1,073 lines, as the main cost of the eval apparatus, so the new starts have to reuse the endings that exist.

Three constraints come from outside the design.
The stand-in `claude` of the fixture test computes nothing that the harness decides, so the program does every subtraction.
`ruff.toml` refuses a function with more than five parameters.
The harness can spend more than its ceiling, and it can spend all of it without calling its result partial.

## Measured on the harness

Claude Code 2.1.332 on 2026-12-08, a scratch plugin of three one-word cases on haiku, one run of the harness for each row.
The 13 runs cost about 0.02 USD at list price.

| Start | Exit | Result | The harness printed |
| --- | --- | --- | --- |
| No ceiling, 1 run for each case | 0 | `partial: false`, no key `partialReason`, 3 cases, `costUsd` 0.0038 | `3 case(s) · 5s · $0.00` |
| `--max-cost-usd 0.002`, 1 run for each case | 2 | `partial: true`, `partialReason: "cost_ceiling"`, `costUsd` 0.0026, 2 cases, the third absent | `⚠ cost ceiling $0.002 hit; skipping remaining cases` |
| `--max-cost-usd 0.002`, 3 runs for each case | 2 | The same fields, 1 case with 2 of its 3 runs | The same warning |
| `--max-cost-usd 0.003`, 1 run for each case | 0 | `partial: false`, all 3 cases, `costUsd` 0.0038 | `⚠ cost ceiling $0.003 exceeded: $0.00 spent by runs already in flight when it was crossed; nothing was skipped` |
| `--max-cost-usd 0` | 2 | A result with `partial: true`, `cost_ceiling`, `cases: []` | `0 case(s) · 0s · $0.00 · ⚠ partial (cost ceiling hit)` |
| `--max-cost-usd -1`, and `abc` | 1 | No result file | `Error: --max-cost-usd must be a number, 0 or more` |
| `--max-cost-usd 1e-3`, `5e-05`, `0.0019999999999999996` | 2, 0, 2 | Read as the number | The number in the warning |
| `--eval-dir plugins/scratch/evals` | 0 | The `dir` of each case stays a path from the root | |
| `--eval-dir plugins/no-such-plugin/evals` | 1 | No result file | `No eval cases found under <root>.` |
| `ANTHROPIC_API_KEY` set to the empty string, 1 case | 0 | The run used the login and cost 0.0013 | |

No case directory that this repository ever tracked held a `case.yaml` without a `prompt.md` (read from `git log --all`).
Entering `devenv shell` in a fresh clone left no `prompt.md` and no `case.yaml` that git does not track (one clone, 128 such files found and 128 tracked).

## Usage

A start of one commit, narrowed to one plugin:

```sh
compare-evals --at origin/main --plugin discover
```

```text
at: 6a61d25985ddf2bf756a57bede2134bb49e433a8 (origin/main)
claude: 2.1.332 (Claude Code)
granted tools: none
ceiling: 25 USD

case                                             6a61d25
plugins/discover/evals/brainstorm-no-docs        1.00 (3 runs)
plugins/discover/evals/interview-names-questions 0.67 (3 runs)

plugins/discover/evals/interview-names-questions at 6a61d25: grader names-each-question failed in 1 of 3 runs

cost: 6a61d25 1.84 USD
```

The scores, the grader and the costs in these examples are made up.
The harness starts once, through `devenv shell` in a clone of the commit, with `--eval-dir plugins/discover/evals --runs 3 --model sonnet --max-cost-usd 25.0` among its words.

A comparison keeps its command line and gains the ceiling line in its header.
Its base run gets `--max-cost-usd 25.0`, and its head run gets what the base run left, such as `--max-cost-usd 21.88`.

A comparison whose base run used the ceiling up prints the table of the base run and ends with status 1:

```text
the eval run at base was cut short (cost_ceiling): the table may lack cases
the eval run at head did not start: the eval run at base cost 10.44 USD, and the ceiling of this start is 10 USD
a run of a case cost 1.04 USD on average at base (10 runs of 4 cases), and a start under a higher ceiling pays for every case again
```

A start with a key in the environment and no ceiling of its own is a usage error, with status 2 and no run:

```text
compare-evals: error: ANTHROPIC_API_KEY is set, and such a key pays for every run in place of the subscription login without the run saying so. The default ceiling of 25 USD does not count then, so name the ceiling of this start with --max-cost-usd
```

## Shape

A start is one or two runs of the harness under one ceiling.
`parse_arguments` turns the command line and the one variable into an `Options` that always holds a ceiling that counts.
`suite_runs` turns the `Options` into one or two `SuiteRun` values, each checked out and ready to start, and it is the only reader of `Options.compares`.
One loop in `run_start` starts them in order.
Each run gets what the results before it left, and the loop ends at the first run that gives no result.
A run that died, a result that cannot be read and a run that did not start because nothing was left are that one ending.

```python
Ceiling = t.NewType("Ceiling", float)
"""An amount in USD at list price that a run of the harness may spend: finite and above 0."""

DEFAULT_CEILING: Ceiling = Ceiling(25.0)
DEFAULT_RUNS: str = "3"
DEFAULT_MODEL: str = "sonnet"


class StartError(Exception): ...  # was CompareError


class RunError(StartError): ...  # also a run that did not start, which said nothing


@dataclasses.dataclass(frozen=True, slots=True)
class Options:
    revision: str  # the one commit that the command line names: the base, or the commit of `--at`
    compares: bool  # whether the working tree runs too, as head
    granted: tuple[str, ...]
    eval_options: tuple[str, ...]  # [--eval-dir plugins/NAME/evals] [--case GLOB] --runs N --model MODEL
    ceiling: Ceiling  # of the whole start, and never a word of eval_options


@dataclasses.dataclass(frozen=True, slots=True)
class SuiteRun:
    label: str  # `base`, `head`, or the abbreviated hash of a start of one commit
    header: str  # its line of the header, such as `at: <hash> (origin/main)`
    commit: str  # the full hash of what the checkout holds, for head the commit of the working tree
    checkout: pathlib.Path  # the clone, and the output directory of the run
    launcher: Launcher


@dataclasses.dataclass(frozen=True, slots=True)
class Printed:  # was Comparison
    lines: tuple[str, ...]
    error: str | None


def ceiling(text: str) -> Ceiling: ...  # argparse type: a finite number above 0
def cases_of_plugin(text: str) -> str: ...  # argparse type: NAME without a slash, to `plugins/NAME/evals`
def parse_arguments(arguments: ct.Sequence[str], environment: ct.Mapping[str, str]) -> Options: ...
def repository_root() -> pathlib.Path: ...  # the first half of working_tree_root
def check_working_tree_shell(root: pathlib.Path) -> None: ...  # the second half, for a comparison only
def suite_runs(
    options: Options, root: pathlib.Path, scratch: pathlib.Path, in_commit_shell: Launcher, in_this_shell: Launcher
) -> tuple[SuiteRun, ...]: ...
def left_for(run: SuiteRun, whole: Ceiling, done: ct.Sequence[tuple[SuiteRun, Result]]) -> Ceiling: ...
def run_suite(run: SuiteRun, scratch: pathlib.Path, options: Options, may_spend: Ceiling) -> Result: ...
def run_start(options: Options) -> Printed: ...  # was compare
def print_start(arguments: ct.Sequence[str]) -> int: ...  # was print_comparison
```

The decisions that carry the design:

- **One kind of start.** One string and one flag cannot say both kinds or neither. The command line gets there through an argparse group that requires exactly one of `base` and `--at`.
- **A ceiling that counts.** `Options.ceiling` is not optional, and `parse_arguments` refuses to fill in the default while the key is set to a non-empty value. No code after the parser reads the environment for the ceiling, and every run still gets the environment as it is.
- **A checked amount.** Only `ceiling`, `left_for` and the default make a `Ceiling`, and `run_suite` takes nothing else, so the type checker refuses a call with a plain subtraction.
- **What is left is derived.** `left_for` subtracts the cost of each result so far from the ceiling of the start. Nothing holds a running total, so the amount cannot disagree with the cost line.
- **The amount decides, never the reason word.** The next run starts when more than 0 is left. `left_for` raises `RunError` otherwise, with the two lines shown above.
- **The word for the harness is `repr`.** It is the shortest decimal that reads back as the same number, so it rounds nothing up past the ceiling and never turns an amount above 0 into `0`. A ceiling in the header and in a message prints with `:g`, so that a small one never reads `0.00`.
- **One lookup of a case.** `commit_has_case` answers for every run, because `SuiteRun.commit` holds the commit of the working tree for head. `working_tree_has_case` goes. The check that a result names only cases of its own commit runs for every run, where it ran for head alone.
- **The devenv shell of the working tree is a demand of the head run.** `suite_runs` checks it where it builds one, so a start of one commit runs from any shell.
- **Status.** 0 when every run of the start gave a result and a table is printed. 1 when a run gave none or did not start, after the table of the runs that did. 2 for a usage error, which the refusal for the key is.

The surface that an operator learns grows by three options.
Behind it sit the split of the ceiling over the runs, the rule for a run that does not start, the estimate and the choice of `devenv shell` for a start of one commit.

## Synthesis decision

Two candidates sketched the shape through `build:arena`, both on fable, since the harness offers no other model that is not weaker than the lead's.
Candidate 1 made the runs data and ran them in one loop.
Candidate 2 made the kind of start a union type with one top-level function for each kind.
The lead and a judge in a fresh context scored both against six criteria before either saw the other's scores.
Both picked candidate 1, the judge by 25 of 30 against 20.

Candidate 2 writes three endings and the scratch block a second time for a start of one commit, deletes nothing, and keeps the checkout of a run as a convention that two places know.
Its own rationale says that the next thing a run needs forces a type that holds a run.

Taken from candidate 2:

- The five-parameter limit of `ruff.toml`, which the sketch of candidate 1 broke. `suite_runs` resolves the revision itself and so needs no sixth parameter.
- A scenario for a start of one commit from the devenv shell of another directory.
- The question of how a small ceiling prints, which `:g` answers.

Taken from the judge:

- The mean in the estimate is taken over runs, not over cases, because a base run that the ceiling cut short inside a case would give a mean that is too low.
- The estimate says that a start under a higher ceiling pays for every case again.
- The refusal reads the default amount from the constant.
- No message is built for more than two runs.

Rejected from candidate 2: the union type, which costs about 18 lines for a difference that one function reads, and the second usage line, which lists every option twice.

## Tradeoffs accepted

- Three renames (`CompareError`, `Comparison` and the parameter `side`) touch about 45 lines and add none, in exchange for no name that calls a start of one commit a comparison.
- Two error texts change, in three existing checks, in exchange for no branch on the number of runs after `suite_runs`.
- A revision that names no commit, and a comparison outside its devenv shell, are refused after the scratch directory was made and removed, in exchange for one function that owns everything git decides.
- Every result is checked against its own commit, in exchange for one lookup. A result that names a case which its commit does not hold ends the start after that run was paid for.
- `RunError` also stands for a run that never ran, in exchange for one handler.
- A head run starts on a remainder of a cent and pays for one run of one case. The harness overshoots by up to one run in each of its own runs, and a floor would be a second rule.
- The estimate is a price for one run of a case and no total, because a total needs the number of cases at the commit, and the program enumerates none.

## Alternatives considered

| Alternative | What it hides and exposes | Why it lost |
| --- | --- | --- |
| A second top-level function for a start of one commit | It hides nothing more, and the command line is the same | Its endings are written twice, and a head run that does not start is a sixth ending in `compare` |
| A budget object that each run debits | It reads well at the call | It repeats the sum of the result costs as mutable state |
| An enumeration of the cases of a commit, for a total in the estimate | It would give a ceiling to type | It repeats the harness's own selection by `--case` and `--eval-dir`, which goes stale without a failing check |
| The refusal as an error with status 1, like a missing `XDG_RUNTIME_DIR` | It keeps the environment out of the parser | `Options` would need a field that says whether the ceiling was named |

## Open questions and risks

- The program grows by more than the 112 lines that the design of issue 301 estimated. The judge counted 160 to 180 from the sketch. The pull request reports the measured number.
- Does the estimate serve as one price for a run of a case, or do you want a total, at the cost of the program counting cases?
- Is status 2 right for the refusal for the key, or do you want status 1, as for the other refusals about the environment?

## Next implementation step

Land the renames as a commit of their own, then replace `compare` with `suite_runs` and `run_start` for a comparison alone, with no new option, and run the fixture test: its 236 checks prove the loop before any new behaviour is added.

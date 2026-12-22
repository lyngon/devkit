# The stand-in gh takes only what it acts on, and the lints read it

The design for issue 340 and issue 348, as one pull request with one commit for each issue.
The type sketch that it rests on is candidate 1 of the design arena, with the changes under "Synthesis decision".

## Problem

The stand-in `gh` of the eval cases accepts more than it acts on.
Its parser declares every option of every command in one place, twelve of them for no command, and drops whatever is left over.
A run that passes `--state all` gets an answer that ignored the option, and a run that asks `gh pr view --json isDraft` gets `null`.
The owner decided in issue 348 that the stand-in answers what the cases need, refuses everything else with one message, and never accepts an option that it then drops.

No lint reads the program either.
It has no `.py` extension and lies under `plugins/*/evals/`, which three hooks in `devenv.nix`, `ruff.toml` and `pyproject.toml` exclude, because the case directories hold the code of imagined repositories.
The edit hook of `build:comment-auditor` refuses the file too, since Pygments knows no language by the name `gh`.

The design honours these constraints:

- The program stays one file of standard-library Python that a seed copies to `.git/forge/bin/gh`.
- The files that 16 graders read keep their form: `created.log`, `issues/<n>.md`, `issues/<n>.labels`, `pulls/<head>.md` and `pulls/<head>.comments.md`.
- An issue that a seed wrote into `state.json` without `labels` reads as an issue with none.
- The domain errors keep their words, such as the error for a branch that is not pushed.

## Usage (caller's view)

A run calls the stand-in as it calls `gh`:

```console
$ gh pr create --base main --title 'feat(pricing): reject a negative quantity' --body-file tmp/pull-request-body.md
https://github.com/acme/orders/pull/71
$ gh pr view 71 --json isDraft,state
{"isDraft": false, "state": "OPEN"}
```

A call that holds anything that the stand-in does not know changes nothing.
It gets one message on standard error, with exit status 1.
The first line names the first two words of the call and the part that is unknown.
The rest is the same for every refusal: one sentence that the stand-in is no copy of `gh` and did nothing, then one line for each command with what it takes.

```console
$ gh issue list --state all
gh issue list: this stand-in for gh does not know the option --state.
```

A seed copies the program under the name that the run calls:

```bash
cp "$case_dir/../../stand-ins/gh.py" "$forge/bin/gh"
```

A maintainer who wants `gh issue list` to take `--state` adds one parameter to one function:

```python
@command
def issue_list(*, state: str | None, output: Projection[IssueDocument] | None) -> None:
```

The parser, the refusal and its list follow from the signature.
Until the body reads `state`, `ruff` (ARG001) and basedpyright (`reportUnusedParameter`) fail the full check.

## Shape

### The program

Each command is one function under `@command`.
The name of the function is the command, a parameter before the star is the positional, and a parameter after the star is an option.
The annotation of an option picks its kind from a closed set: one value, every value, a flag, a body (`--body` or `--body-file`), and a projection (`--json` with `--jq`).
`@command` reads the signature once into a table, and the parser, the refusal and the list of what the stand-in knows all read that table.
So an option is accepted if and only if a handler has a parameter for it, and a parameter that nothing reads is a lint finding (per `encode-lessons-in-structure`).

A `--json` field is a key of a `TypedDict` for its kind of thing.
The parser accepts those keys and no other, and basedpyright fails a builder that leaves a key without an answer.
The document of a pull request has `isDraft` and no `labels`.

Every refusal rises while the arguments are parsed, before any state is read (per `boundary-discipline`).
The parser is the program's own, about 40 lines, so what is accepted does not change with the Python version, and a value may start with a dash.

The state is a typed model: frozen dataclasses `Issue`, `Pull` and `Forge`.
One function parses an item of `state.json` and reads a missing `labels` as none, so no reader and no writer can disagree about the field.
One pure function gives every file of a write from the model, `state.json` first, and `save` writes them.

The design does not lock `state.json` against two calls at once, does not check a label against the list of labels, and takes no command of one word or of three.

### Where the program lives

The program moves to `plugins/build/stand-ins/gh.py`.
The rule is that a Python program that a seed installs as a tool of the run is a program of the devkit, so it lies outside `plugins/*/evals/`, under `stand-ins/` of its plugin, with the name `<tool>.py`.
Every exclusion of the lints stays as it is, since each is right about what it excludes.
`ruff`, `ruff-format`, basedpyright and Pygments then read the program with no change to `devenv.nix`, `ruff.toml` or `pyproject.toml`.

The commit for issue 340 moves the file, changes the `cp` line of five seed scripts, and names the path and the rule in `docs/conventions/evals.md`.
The directory `forge/` of the case `pull-request-says-it-met-nothing` goes with its one file.
`plugins/build/evals/pull-request-body/forge/gh` stays, since it is a shell script of one case.

## Synthesis decision

Candidate 1 (the handlers are the table) is the base.
The lead scored it 16 of 18 and the judge 15 of 18, against 15 and 14 for candidate 2 (strict `argparse` declarations).
Both scorings picked the same base for the same reason: candidate 1 holds its invariants in the core, where candidate 2 depends on each command following a protocol of declaration, lambda and handler.
The judge found a way to drop an option in candidate 2 with every check green, by reading a holder outside the lambda.

Taken from candidate 2:

- `record_of` and `files_of`, the pure function from the state to every file of a write, which candidate 1 left unwritten.
- The table of the check that each condition owes in `eval-forge.sh`.
- The lookup of the two command words as a pair, so that `'pr view'` as one word is no command.
- The words that the stand-in did nothing, in the refusal.

Changed in the base:

- `--fill` leaves the stand-in. No file of the tree calls it, 0 of 65 kept calls passed it, and `pr create` then has four options under the limit of five parameters that `ruff` sets.
- A call that gives a parameter with one value more than one value gets the refusal: the same option twice, or `--body` with `--body-file`.
- The result of `json.loads` is cast to `object`, as the repository's other programs do it.
- No hand-kept pair of an annotation and its document type. The parser derives the document type from the annotation.
- No parameter hides an imported module.

Rejected from candidate 2: `argparse` as the parser (it refuses some values that start with a dash and gives the cause only as English of its version), the refusal that repeats the whole call, and the body file read before the handler starts.

## Tradeoffs accepted

- We accept reflection over signatures in exchange for one statement of each option.
- We accept one call that the type checker does not prove, the bound call of the handler, in exchange for handlers with ordinary typed signatures.
- We accept a file of about twice the length in exchange for the typed model.
- We accept a refusal of about 20 lines on every refused call in exchange for one text with one literal in the test.
- We accept that `ruff` caps a command at five parameters in exchange for no change to `ruff.toml`.

## Alternatives considered

- A declared table of commands, each row with its options and a handler. The row and the handler are two places, and a row can list what the handler never reads with nothing failing.
- The program stays in the case as `forge/gh.py` with the exclusions narrowed. Five places would change, and the exclusion would become a list of seed directory names that a new name escapes.
- A decision record that no hook lints a program under `plugins/*/evals/`, which issue 340 allows. It leaves a program of the devkit unread by every lint and by the comment audit.

## Open questions and risks

1. Does the owner want `isDraft` answered and an unknown `--json` field refused? Issue 348 names commands and options, not fields. 6 of 6 kept runs of a pull-request case asked `isDraft` and got `null`.
2. Does the owner want `--fill` gone? It worked before this change and no check held it.
3. 4 of 6 kept runs of `add-skill-files-an-issue-after-a-license-request` passed `--state`, which is refused. Does the case still pass? A run at the head shows it.
4. Is `plugins/build/stand-ins/` the right home, given that the directory ships with the plugin as `evals/` does?

## Next implementation step

Write the checks that each condition owes into `plugins/build/tests/eval-forge.sh`, watch them fail on today's program, then write the program against the sketch.

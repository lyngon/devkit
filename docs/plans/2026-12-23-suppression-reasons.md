# A suppression needs its reason: design of the check for issue 232

This file holds the design of work in progress.
The change that finishes the work removes it.

## Problem

Three `# noqa` suppressions lost their reasons in pull request 231 with nothing failing (issue 229).
`conventions:python` asks for the reason in prose, and neither ruff nor basedpyright has a rule for it.
Issue 232 asks that `devenv test` and a commit fail a `# noqa: CODES`, a `# ruff: noqa: CODES` or a `# pyright: ignore[rules]` comment that no reason follows, in every repository that imports the baseline, with a message that names the form to write.

Four constraints shape the design.

- The comments belong to two other tools. A probe of ruff 0.16.3 and basedpyright 1.39.8 showed that both read a suppression only in a comment and only right after a `#`, never in a string.
- The baseline declares no Python hook today. This is the first baseline hook that a repository's Python files can fail, and it runs on the `python3` of that repository's nixpkgs pin.
- Every clause of a condition needs a check that fails without it, so each tolerance in a pattern costs a fixture.
- A fixture test of a baseline program is registered by hand in the root `devenv.nix`, and each throwaway `devenv` run adds to every later full check.

## Usage (caller's view)

A repository that imports the baseline writes nothing.
The hook is on, and it gets every Python file and stub of a commit, or all of them in `devenv test`.

A failing commit prints one line for each suppression without a reason:

```text
error: src/limits.py:2: reason-follows-suppression: say why in a second comment after the suppression, in the form # noqa: CODE  # reason
```

The fix is on that line:

```python
limit = 3  # noqa: PLR2004  # two retries
```

A file that Python cannot read as source fails its own path in one line that names the remedy.
A repository leaves generated files out with `excludes` on the hook, as it does for every hook.

## Shape

The program is `devenv/suppression-reasons.py`, on the standard library alone.
The hook's wrapper calls it with the file names.

The data shape is a table `FORMS` with one row for each form: the pattern that a part of a comment starts with, and the form that the message prints.
The organizing structure is the comment cut at each `#` into parts.
A part is a suppression when a row's pattern matches at its start.
A suppression has its reason when a later part of the same comment holds more than white space.
The program never reads the codes, the rules or the words of a reason.

| Row | A part starts with | The message prints |
| --- | --- | --- |
| 1 | `noqa`, in any letter case | `# noqa: CODE  # reason` |
| 2 | `ruff`, `:`, `noqa`, with any white space between | `# ruff: noqa: CODE  # reason` |
| 3 | `pyright:`, then `ignore` | `# pyright: ignore[rule]  # reason` |

Four functions carry the flow:

```python
def bare_suppressions(comment: str) -> list[Form]: ...
def read_comments(path: str) -> list[Comment] | Unreadable: ...
def check(path: str) -> list[str]: ...
def main(arguments: list[str]) -> int: ...
```

`read_comments` is the one boundary.
It takes the comment tokens from Python's `tokenize` and returns `Unreadable` for a file that the tokenizer refuses.
`bare_suppressions` is pure and is the only place that knows what a suppression and a reason are.
The exit status is 0 when every file was read and no suppression lacks its reason, and 1 otherwise.
A passing run prints nothing.

The hook is `suppression-reasons` in `devenv/devenv.nix`, on by default, with `types_or` of `python` and `pyi` and no option of its own.
Every value is a `lib.mkDefault`.

Three proofs hold the design:

- `devenv/tests/suppression-reasons.sh` gets the hook as built and runs each case on it under `env -i`. Its cases cover each form with and without a reason, the spellings that the tools read, text in a string, and each kind of unreadable file.
- The commit fixture gains four commits in a repository that imports the baseline: a Python file with reasons passes, a Python file and a stub without one are refused, and a text file with the same line passes. The fixture is renamed from `structure-checks-the-commit.sh` to `baseline-checks-the-commit.sh`, because it then proves two hooks.
- `plugins/repo/tests/python-templates-pass-the-full-check.sh` gains one line that expects the hook's `Passed` line in a consumer's `devenv test`.

Two pages change with the hook.
In `conventions:python`, one bullet of the section "Checks" holds the three forms and names the hook, and the two bullets that told the reader to "silence a single finding" go.
The hook list of `plugins/repo/skills/init/references/devenv.md` gains the hook.

## Synthesis decision

Two candidates sketched the design, both on the lead's model, and a judge on another model scored them.
The lead and the judge each picked candidate 1 as the base.

- Base, from candidate 1: the Python program on comment tokens, the table of forms, the union for an unreadable file, and the four commits in the commit fixture.
- Graft from candidate 2: the program-level test runs the built hook under `env -i`, so every full check proves the wrapper's own interpreter.
- Graft from candidate 2: the single bullet in `conventions:python`, which removes more of the prose that the check replaces.
- Rejected from candidate 2: bash and grep over lines. A line pattern also fails a string or a docstring that names a suppression, which neither tool reads, and `use-purpose-built-tools` asks for the parser of the format.
- Rejected from candidate 2: a `jq` line over the generated configuration as the proof for a consumer. It reads configuration where a refused commit shows behaviour.

Candidate 2 measured that both designs find the same 18 suppressions in this repository, so no tracked line tells a line reader from a token reader today.

## Tradeoffs accepted

- We accept that the hook asks a reason of comments that the tools do not read as live, such as `# noqas` or lower-case codes, in exchange for three patterns that end at the directive word.
- We accept that a blanket `# noqa` needs a reason too, although ruff already fails it, in exchange for no clause that tells the two apart.
- We accept that a file which Python cannot tokenize fails the hook, in exchange for never passing a file unread.
- We accept exit codes 0 and 1 and a silent pass, unlike `validate-documents.py`, in exchange for no state that only a test reads.
- We accept a commit fixture that proves two hooks under a new name, in exchange for no new `devenv` run in every later full check.

## Alternatives considered

- A line pattern in bash with grep, as `prose-lint.sh` does. It needs no interpreter and reads broken files, and it fails strings and docstrings.
- Asking ruff or basedpyright which suppressions they read. The grammar would stay with its owner, but ruff exits 0 on a file that it cannot read, and the hook of every repository would carry a linter.
- A setting of either tool. Neither has one that asks for a reason.
- A parser of codes and rules into a typed suppression. Nothing reads the codes, and the grammar would be a second copy of two tools' grammars.

## Open questions and risks

- Should the hook read `# ruff: ignore[CODE]`, `# ruff: disable[CODE]` and `# ruff: file-ignore[CODE]`? ruff 0.16.3 reads each as live, by one probe of each candidate, and its preview rule RUF105 asks for `ruff: ignore` in place of `noqa`. The issue names none of them and no real session wrote one, so the design leaves them out. Each would be one row.
- Should it read `# flake8: noqa: CODES`, `# pyright: basic` and `# pyright: <rule>=false`? Each silences findings for a file with nothing failing, by the lead's probe. The design leaves them out for the same reason.
- Does the new bullet in `conventions:python` alter an outcome, so that it owes an eval case? The lead reads it as wording, since the hook now holds the outcome.
- Risk: every repository that imports the baseline fails on each suppression without a reason after its next update of the `lyngon` input.

## Next implementation step

Write `devenv/tests/suppression-reasons.sh` with its wrapper and its `enterTest` line, see it fail for want of the program, then add `devenv/suppression-reasons.py` and the hook.

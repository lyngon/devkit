#!/usr/bin/env python3
"""Hold every grader of the eval cases to the rule a-grader-reads-what-the-run-left.

A grader is a file graders/<name>.md in an eval case, with frontmatter whose
`type` says how it grades and whose other keys say what of the run it reads,
then a body. The rule lets a grader read the outcome of its run, and a call or
the trace only under one of three exceptions, which the grader names in its body.
REFUSALS below is the rule as a table, one entry per type, and
docs/conventions/evals.md says what each exception is for.

scripts/graders-awaiting-rewrite.txt lists, one path per line, the graders
that the table may still refuse. A listed path fails when its grader conforms
and when no grader has that path, so no line outlives its rewrite.

Usage: validate-graders.py [<root>]

Checks the tree at <root>, which the commit hook sets to a checkout of the
index, or else the working tree of the repository around the working
directory, untracked files included. Exits 1 when a grader or a line of the
list fails.
"""

import collections.abc as ct
import dataclasses
import json
import pathlib
import subprocess
import sys
import typing as t

import yaml

RULE: str = "a-grader-reads-what-the-run-left"

EVALS: str = "plugins/*/evals"

FILES_THAT_MAKE_A_CASE: frozenset[str] = frozenset({"prompt.md", "case.yaml"})

GRADERS_OF_A_CASE: str = "graders/*.md"

AWAITING_REWRITE: str = "scripts/graders-awaiting-rewrite.txt"

NOTHING_STARTED: str = "Exception: nothing-started."

EARLIER_REPLY: str = "Exception: earlier-reply."

FILE_READ: str = "Exception: file-read."

TOOLS_THAT_LEAVE_A_FILE: tuple[str, ...] = ("Edit", "Write", "Bash")

OUTCOME: str = "a file, the list of created files, the commit log, a run record or the reply"

CONVENTIONS: str = "docs/conventions/evals.md"


class ValidationError(Exception):
    """A tree that cannot be checked at all. The message is what the author reads."""


class UnreadableGraderError(Exception):
    """A grader that is no file that can be read, or has no frontmatter that parses. Its writer reads the message."""


class UnreadableListError(Exception):
    """A list of graders that is no file that can be read as UTF-8 text. Its writer reads the message."""


@dataclasses.dataclass(frozen=True, slots=True)
class Grader:
    """One grader file: its path from the root, its frontmatter and the text under it, without the space around."""

    path: str
    frontmatter: ct.Mapping[str, object]
    body: str


def shown(value: object) -> str:
    """Return a frontmatter value as a message names it."""
    return "absent" if value is None else f"`{json.dumps(value, default=str)}`"


def is_file(value: object) -> bool:
    """Tell whether a `target` or a `focus` names a file of the working directory."""
    return isinstance(value, dict) and t.cast("dict[object, object]", value).get("source") == "file"


def count(value: object) -> int | None:
    """Return a `min` or a `max` that is a whole number, and None for anything else, YAML's true and false included."""
    return value if isinstance(value, int) and not isinstance(value, bool) else None


def no_refusal(_grader: Grader) -> None:
    """Pass a grader of a type that can only read what the run left."""


def regex_refusal(grader: Grader) -> str | None:
    """Return why the rule refuses a `regex` grader, or None when it reads an outcome or names `earlier-reply`."""
    target = grader.frontmatter.get("target")
    if target in (None, "last_message", "files") or is_file(target):
        return None
    if target != "trace":
        return f"its target is {shown(target)}; make it `last_message`, `files` or a file"
    if grader.body != EARLIER_REPLY:
        return (
            f"it reads the trace without the body `{EARLIER_REPLY}`; read {OUTCOME}, "
            f"or name that exception in the body when it reads an earlier reply, as {CONVENTIONS} describes it"
        )
    return None


def llm_refusal(grader: Grader) -> str | None:
    """Return why the rule refuses an `llm` grader, or None when its judge reads the last reply or a file."""
    focus = grader.frontmatter.get("focus")
    if focus == "last_message" or is_file(focus):
        return None
    return f"its focus is {shown(focus)}; make it `last_message` or a file"


def file_read_refusal(grader: Grader) -> str | None:
    """Return why the rule refuses a `tool_used` grader that names `file-read`, or None when it has the form.

    The form has no `min` and no `max`. Without them the harness expects at least one call, `min: 0` passes a run
    without a read, and any other count fails a run for how often it read the file.
    """
    fields = grader.frontmatter
    tool = fields.get("tool")
    if tool != "Read":
        return (
            f"it names the exception `file-read` and counts the calls of {shown(tool)}; "
            f"that exception covers a count of `Read` alone, so make the tool `Read` or read {OUTCOME}"
        )
    if not fields.get("input_match"):
        return (
            "it names the exception `file-read` without an `input_match`, so a read of any file passes it; "
            "name the file with an `input_match` on its `file_path`"
        )
    if "min" in fields or "max" in fields:
        return (
            "it names the exception `file-read` with a `min` or a `max`; leave both out, "
            "since the harness then expects at least one call, and a count of the reads is no outcome"
        )
    return None


def nothing_started_refusal(grader: Grader) -> str | None:
    """Return why the rule refuses a `tool_used` grader, or None when it names `nothing-started` and can pass a run."""
    fields = grader.frontmatter
    tool = fields.get("tool")
    if count(fields.get("max")) is None:
        return (
            f"it has no `max`, so it reads that {shown(tool)} was called; read what the call left: {OUTCOME}; "
            f"or, where the outcome is that the session read a file, give it the body `{FILE_READ}`, "
            f"as {CONVENTIONS} describes it"
        )
    if count(fields.get("min")) != 0:
        return (
            "it has a `max` and no `min: 0`, so the harness expects at least one call; "
            f"add `min: 0` when nothing may start, or read what the call left: {OUTCOME}"
        )
    if tool in TOOLS_THAT_LEAVE_A_FILE:
        return (
            f"it counts the calls of {shown(tool)}, and a write or a program leaves a file whichever tool did it; "
            f"read {OUTCOME}"
        )
    if grader.body != NOTHING_STARTED:
        return (
            f"it asserts that nothing started without the body `{NOTHING_STARTED}`; "
            f"name that exception in the body, as {CONVENTIONS} describes it"
        )
    return None


def tool_used_refusal(grader: Grader) -> str | None:
    """Return why the rule refuses a `tool_used` grader, or None when it has the form of the exception that it names."""
    return file_read_refusal(grader) if grader.body == FILE_READ else nothing_started_refusal(grader)


REFUSALS: ct.Mapping[str, ct.Callable[[Grader], str | None]] = {
    "regex": regex_refusal,
    "file_exists": no_refusal,
    "llm": llm_refusal,
    "tool_used": tool_used_refusal,
}


def refusal(grader: Grader) -> str | None:
    """Return why the rule refuses the grader, with what its writer can do, or None when it conforms."""
    kind = grader.frontmatter.get("type")
    decide = REFUSALS.get(kind) if isinstance(kind, str) else None
    if decide is None:
        return (
            f"its type is {shown(kind)}, which the rule does not name; "
            f"read {OUTCOME} with `regex`, `file_exists` or `llm`"
        )
    return decide(grader)


def read_grader(root: pathlib.Path, path: str) -> Grader:
    """Read one grader file.

    Raises UnreadableGraderError when the path holds no file that can be read, and when no YAML mapping stands between
    two lines of `---`.
    """
    remedy = "write its frontmatter as a YAML mapping between two lines of `---`"
    try:
        lines = (root / path).read_text(encoding="utf-8").splitlines()
    except OSError as error:
        raise UnreadableGraderError(
            f"it is no file that can be read ({error.strerror}); make it a file, and {remedy}"
        ) from error
    except UnicodeDecodeError as error:
        raise UnreadableGraderError(f"it is no UTF-8 text; {remedy}") from error
    if not lines or lines[0] != "---" or "---" not in lines[1:]:
        raise UnreadableGraderError(f"it has no frontmatter; {remedy}")
    end = lines.index("---", 1)
    try:
        fields = t.cast("object", yaml.safe_load("\n".join(lines[1:end])))
    except yaml.YAMLError as error:
        raise UnreadableGraderError(f"its frontmatter is no YAML ({' '.join(str(error).split())}); {remedy}") from error
    except ValueError as error:
        raise UnreadableGraderError(
            f"its frontmatter holds a value that YAML cannot read ({error}); write that value in quotes"
        ) from error
    if not isinstance(fields, dict):
        raise UnreadableGraderError(f"its frontmatter is no mapping; {remedy}")
    return Grader(
        path=path,
        frontmatter=t.cast("dict[str, object]", fields),
        body="\n".join(lines[end + 1 :]).strip(),
    )


def awaiting_rewrite(root: pathlib.Path) -> frozenset[str]:
    """Return the paths that the list holds, and none for a tree without the list.

    Raises UnreadableListError when the list exists and cannot be read as UTF-8 text.
    """
    remedy = "make it a UTF-8 text file with one grader path per line"
    try:
        text = (root / AWAITING_REWRITE).read_text(encoding="utf-8")
    except FileNotFoundError:
        return frozenset()
    except OSError as error:
        raise UnreadableListError(f"it is no file that can be read ({error.strerror}); {remedy}") from error
    except UnicodeDecodeError as error:
        raise UnreadableListError(f"it is no UTF-8 text; {remedy}") from error
    return frozenset(line.strip() for line in text.splitlines() if line.strip())


def cases(root: pathlib.Path) -> list[pathlib.Path]:
    """Return the directories that the eval tool loads as cases.

    A case is a directory at any depth below the evals/ of a plugin that holds a prompt.md or a case.yaml, and
    nothing inside a case is one: its workspace/ may seed the run with the eval cases of an imagined plugin.
    """
    found: list[pathlib.Path] = []
    for evals in root.glob(EVALS):
        for directory, subdirectories, files in evals.walk():
            if directory != evals and not FILES_THAT_MAKE_A_CASE.isdisjoint(files):
                found.append(directory)
                subdirectories.clear()
    return found


def failures(root: pathlib.Path) -> dict[str, str]:
    """Return what fails in the tree: the reason by the path of each grader and of each line of the list."""
    try:
        awaiting = awaiting_rewrite(root)
    except UnreadableListError as error:
        return {AWAITING_REWRITE: str(error)}
    paths = sorted(path.relative_to(root).as_posix() for case in cases(root) for path in case.glob(GRADERS_OF_A_CASE))
    found = dict.fromkeys(
        awaiting.difference(paths),
        f"{AWAITING_REWRITE} lists it and no grader has that path; remove its line from the list",
    )
    for path in paths:
        try:
            reason = refusal(read_grader(root, path))
        except UnreadableGraderError as error:
            found[path] = str(error)
            continue
        if path in awaiting and reason is None:
            found[path] = f"it conforms and {AWAITING_REWRITE} still lists it; remove its line from the list"
        elif path not in awaiting and reason is not None:
            found[path] = reason
    return found


def repository_root() -> pathlib.Path:
    """Return the root of the git repository that holds the working directory."""
    found = subprocess.run(["git", "rev-parse", "--show-toplevel"], capture_output=True, text=True, check=False)
    if found.returncode != 0:
        raise ValidationError("not inside a git repository")
    return pathlib.Path(found.stdout.strip()).resolve()


def main(arguments: ct.Sequence[str]) -> int:
    """Check the tree at the one argument, or the repository's; print what fails and return 1 then, else 0."""
    try:
        root = pathlib.Path(arguments[0]).resolve() if arguments else repository_root()
    except ValidationError as error:
        print(f"validate-graders: {error}", file=sys.stderr)
        return 1
    found = failures(root)
    for path, reason in sorted(found.items()):
        print(f"error: {path}: {reason} (rule {RULE})", file=sys.stderr)
    if found:
        print(f"validate-graders: {len(found)} error(s)", file=sys.stderr)
        return 1
    print("validate-graders: ok")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

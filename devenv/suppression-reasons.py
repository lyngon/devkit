#!/usr/bin/env python3
"""Fail a suppression comment in Python source that no reason follows.

A comment is cut at each of its hashes into parts. A part is a suppression
when it starts, after any white space, with one of

  noqa               asked for as   # noqa: CODE  # reason
  ruff: noqa                        # ruff: noqa: CODE  # reason
  pyright: ignore                   # pyright: ignore[rule]  # reason

and its reason is any text in a later part of the same comment. Nothing
behind the word of the directive is read: no code, no rule and no word of
the reason.

Runs at pre-commit with the files to check as arguments. It takes the
comments from Python's own tokenizer, so the text of a suppression inside a
string is no suppression. Each message names its rule and the fix:

  reason-follows-suppression   a second comment with the reason follows each
                               suppression
  file-reads-as-python         Python can read the file as source

It exits 1 when a suppression lacks its reason or a file cannot be read, and
0 otherwise. A run that passes prints nothing.
"""

import dataclasses
import re
import sys
import tokenize
import typing as t


@dataclasses.dataclass(frozen=True, slots=True)
class Form:
    """One kind of suppression: what a part of a comment starts with, and the form that the message asks for."""

    starts: re.Pattern[str]
    asked: str


FORMS: t.Final = (
    Form(re.compile(r"\s*(?i:noqa)"), "# noqa: CODE  # reason"),
    Form(re.compile(r"\s*ruff\s*:\s*(?i:noqa)"), "# ruff: noqa: CODE  # reason"),
    Form(re.compile(r"\s*pyright:\s*ignore"), "# pyright: ignore[rule]  # reason"),
)
REASON_FIX: t.Final = "say why in a second comment after the suppression, in the form"
READ_FIX: t.Final = "make it a file that Python can read as source, or leave it out with excludes on the hook"


@dataclasses.dataclass(frozen=True, slots=True)
class Comment:
    """One comment token of a file: its line, and its text from the first hash to the end of the line."""

    line: int
    text: str


@dataclasses.dataclass(frozen=True, slots=True)
class Unreadable:
    """Why Python cannot read a file as source."""

    why: str


def bare_suppressions(comment: str) -> list[Form]:
    """Return the form of each suppression in the comment that no reason follows, in the order of the comment."""
    parts = comment.split("#")
    return [
        form
        for position, part in enumerate(parts)
        for form in FORMS
        if form.starts.match(part) and not any(later.strip() for later in parts[position + 1 :])
    ]


def read_comments(path: str) -> list[Comment] | Unreadable:
    """Return every comment of the file, read whole as Python reads its source, or why Python cannot read it."""
    try:
        with tokenize.open(path) as source:
            return [
                Comment(token.start[0], token.string)
                for token in tokenize.generate_tokens(source.readline)
                if token.type == tokenize.COMMENT
            ]
    except (OSError, SyntaxError, UnicodeDecodeError, tokenize.TokenError) as error:
        return Unreadable(f"{type(error).__name__}: {error}")


def check(path: str) -> list[str]:
    """Return one line for each suppression of the file that lacks its reason, or one for a file that cannot be read."""
    comments = read_comments(path)
    if isinstance(comments, Unreadable):
        return [f"error: {path}: file-reads-as-python: {READ_FIX}; python3 says: {comments.why}"]
    return [
        f"error: {path}:{comment.line}: reason-follows-suppression: {REASON_FIX} {form.asked}"
        for comment in comments
        for form in bare_suppressions(comment.text)
    ]


def main(arguments: list[str]) -> int:
    """Check each file and return the exit status: 0 when every file was read and none lacks a reason, else 1."""
    found = [line for path in arguments for line in check(path)]
    for line in found:
        print(line, file=sys.stderr)
    return 1 if found else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

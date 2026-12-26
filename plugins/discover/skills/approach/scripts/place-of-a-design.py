#!/usr/bin/env python3
"""Say where the design for a named issue goes, for the skill discover:approach.

    place-of-a-design.py <issue number>

Prints `in place` when the design replaces the body of the issue, and
`a separate issue` when the design is filed beside it. A design goes in place
only where no outsider can change the text after the owner approved it: into an
issue whose author the forge gives the association OWNER, MEMBER or
COLLABORATOR, and into an issue that the account of the session wrote. The
association CONTRIBUTOR is left out, because one merged pull request gives it
to an outsider.

The program asks the forge once, through `gh api graphql` for the repository of
the working directory. The forge itself says whether the account of the token
wrote the issue, so the program compares no login, of which the forge gives an
App three spellings.

When the forge gives no answer, the program prints neither line, leaves what
the forge said on standard error and exits 1, so that a session files nothing
on a guess. Arguments that are no one issue number exit 2 with the usage.
Imports the standard library only, because the baseline promises a shipped
script the interpreter and nothing else. No script tool is a `gh`, so the
program takes `gh` from the PATH of the session that runs it.
"""

import collections.abc as ct
import dataclasses
import enum
import json
import re
import subprocess
import sys
import typing as t

USAGE: str = "usage: place-of-a-design.py <issue number>"
ISSUE_NUMBER: re.Pattern[str] = re.compile(r"[1-9][0-9]*")
QUERY: str = (
    "query($owner:String!,$name:String!,$number:Int!)"
    "{repository(owner:$owner,name:$name){issue(number:$number){authorAssociation viewerDidAuthor}}}"
)
TRUSTED_ASSOCIATIONS: frozenset[str] = frozenset({"OWNER", "MEMBER", "COLLABORATOR"})


class Placement(enum.Enum):
    """Where a design goes. The value is the line that the skill reads."""

    IN_PLACE = "in place"
    A_SEPARATE_ISSUE = "a separate issue"


@dataclasses.dataclass(frozen=True, slots=True)
class Authorship:
    """What the forge says of who wrote an issue."""

    association: str
    by_the_session: bool


class NoAnswerError(Exception):
    """The forge said nothing of who wrote the issue. The message is what the session reads."""


def placement(authorship: Authorship) -> Placement:
    """Return where the design for an issue of that authorship goes."""
    if authorship.association in TRUSTED_ASSOCIATIONS or authorship.by_the_session:
        return Placement.IN_PLACE
    return Placement.A_SEPARATE_ISSUE


def authorship_of(number: str) -> Authorship:
    """Ask the forge who wrote the issue. Raises NoAnswerError when gh fails or its answer holds no issue."""
    asked = subprocess.run(
        [
            "gh",
            "api",
            "graphql",
            "--raw-field",
            f"query={QUERY}",
            "--field",
            "owner={owner}",
            "--field",
            "name={repo}",
            "--field",
            f"number={number}",
        ],
        stdout=subprocess.PIPE,
        encoding="utf-8",
        check=False,
    )
    if asked.returncode != 0:
        raise NoAnswerError(f"gh exited with status {asked.returncode} and no answer on issue {number}")
    match t.cast("object", json.loads(asked.stdout)):
        case {
            "data": {
                "repository": {
                    "issue": {"authorAssociation": str(association), "viewerDidAuthor": bool(by_the_session)}
                }
            }
        }:
            return Authorship(association=association, by_the_session=by_the_session)
        case _:
            raise NoAnswerError(f"the answer of the forge holds no issue {number}: {asked.stdout}")


def main(argv: ct.Sequence[str]) -> int:
    """Print where the design for the issue of the arguments goes. Returns the exit status."""
    match list(argv):
        case [number] if ISSUE_NUMBER.fullmatch(number):
            try:
                found = authorship_of(number)
            except NoAnswerError as error:
                print(f"place-of-a-design.py: {error}", file=sys.stderr)
                return 1
            print(placement(found).value)
            return 0
        case _:
            print(USAGE, file=sys.stderr)
            return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

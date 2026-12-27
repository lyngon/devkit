#!/usr/bin/env python3
"""Make the history that an eval case resumes from the transcript of a recorded session.

A transcript is the file that Claude Code keeps of one session, with one JSON object, a record, on each line. The
turns and the tool results hang off each other by `parentUuid`, and the other records are what the session kept
for itself. A history is a transcript that a case names in `context.history_file` of its case.yaml. A run of the
case resumes it on any machine, in a working directory, a home and a checkout of its own, and the history is
public once it is committed. docs/conventions/evals.md says what a history owes for that, and the program does
each of these to a transcript:

- It writes the checkout of the recording as ~/devkit and the home of the recording as ~, so the working
  directory, which is `cwd` in that home, reads ~/cwd.
- It writes the project directory of the recording as -cwd. Claude Code keeps the transcripts and the memory of
  a working directory under a name that it makes from the path of that directory, with a dash for each character
  that is no letter and no digit.
- It drops the two records in which Claude Code told the session about its machine: the environment record, after
  which a resumed agent hears that its working directory moved, and the instructions of the sandbox, which list
  paths of the home of whoever recorded. A record that hung off a dropped one gets the parent of that one.
- It drops the records of what went over the wire, whose type starts with api-request, and the cost-state record,
  since a resume reports the cost that this record holds as its own.
- It renames each request, message and tool-use ID to its prefix and 24 digits, the same everywhere, so that a
  call still pairs with its result. The typos hook reads the letters of such an ID as misspelled words.
- It moves the cut of a last-prompt record back to the end of a word. Claude Code keeps a prompt there cut at 200
  characters, also in the middle of a word, which the typos hook reads as a misspelling.

Each --replace swaps one more literal text, for what is private to the machine or the account of the recording,
such as the configuration directory of the run or a mail address. At the end the program lists what the texts of
the history still hold that looks like a machine or an account. A text is a string of a record as JSON decodes
it, a key among them, so a path that starts a line of a tool result is on the list. The list holds what starts
with /home/, /run/user/ or /tmp/ and follows no letter, digit, underscore, dot or tilde, and what starts with
-home-, -run-user- or -tmp- and follows no letter, digit, underscore or dash, as the name of a project directory
of such a path does. It also holds each mail address, and each word that holds the login name or the host name of
the machine that runs the program. A person reads that list before the history is committed.

Usage: make-eval-history.py <transcript> <history> --checkout <path> --home <path> [--replace <old>=<new>]...

Exits 1 and writes no history for a transcript that it refuses.
"""

import argparse
import collections
import collections.abc as ct
import dataclasses
import json
import os
import pathlib
import pwd
import re
import socket
import sys
import typing as t

RECORDED_CHECKOUT: t.Final = "~/devkit"

RECORDED_HOME: t.Final = "~"

WORKING_DIRECTORY_IN_THE_HOME: t.Final = "cwd"

RECORDED_PROJECT_DIRECTORY: t.Final = "-cwd"

RECORDS_ABOUT_THE_MACHINE: t.Final = frozenset({"environment", "sandbox_instructions"})

RECORDS_OF_THE_WIRE: t.Final = "api-request"

RECORD_OF_THE_COST: t.Final = "cost-state"

CUT: t.Final = "…"

# In 27 transcripts of Claude Code 2.1.347, every ID of the three kinds was its prefix and 24 letters and digits.
# A shorter or a longer word after such a prefix is a name in code that a session wrote, such as msg_template.
ID: t.Final = re.compile(r"\b(req|msg|toolu)_[A-Za-z0-9]{24}\b")

WORD: t.Final = r'[^\s"]'

# A path of the working directory, such as ~/cwd/tmp/notes.md or ./tmp/notes.md, holds /tmp/ too and names no
# machine.
PATH_OF_A_MACHINE: t.Final = re.compile(rf"(?<![\w.~])/(?:home|run/user|tmp)/{WORD}*")

# The name that Claude Code makes from a path of a machine. A dash and one of the three words also stand in the
# middle of a name such as claude-eval-Zz9-home, and at the start of an option such as --tmp-dir.
PROJECT_DIRECTORY_OF_A_MACHINE: t.Final = re.compile(r"(?<![\w-])-(?:home|run-user|tmp)-[\w-]*")

MAIL_ADDRESS: t.Final = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}")

type Record = dict[str, object]


class TranscriptError(Exception):
    """A transcript or a command line that the program makes no history from; the message is what its user reads."""


@dataclasses.dataclass(frozen=True, slots=True)
class Swap:
    """A literal text of the recording, and the text that a history holds in its place."""

    old: str
    new: str


@dataclasses.dataclass(frozen=True, slots=True)
class Rewriter:
    """Rewrites the texts of a transcript: each swap in the order given, then each ID, numbered as it first appears."""

    swaps: tuple[Swap, ...]
    numbers: dict[str, str] = dataclasses.field(default_factory=dict[str, str])

    def text(self, text: str) -> str:
        """Return a text as the history holds it."""
        for swap in self.swaps:
            text = text.replace(swap.old, swap.new)
        return ID.sub(self._numbered, text)

    def value(self, value: object) -> object:
        """Return a JSON value with every text in it rewritten, and the keys of its objects as they are."""
        if isinstance(value, str):
            return self.text(value)
        if isinstance(value, list):
            return [self.value(element) for element in t.cast("list[object]", value)]
        if isinstance(value, dict):
            return {key: self.value(element) for key, element in t.cast("dict[str, object]", value).items()}
        return value

    def _numbered(self, found: re.Match[str]) -> str:
        return self.numbers.setdefault(found.group(0), f"{found.group(1)}_{len(self.numbers) + 1:024d}")


def project_directory_of(working_directory: str) -> str:
    """Return the name under which Claude Code keeps the transcripts and the memory of a working directory.

    Read from names that Claude Code made. A dash stood for each slash and each underscore of the path in eval
    runs on Claude Code 2.1.347, and for each dot under versions that nobody noted. That every other character
    which is no letter and no digit becomes a dash too is inferred.
    """
    return re.sub(r"[^A-Za-z0-9]", "-", working_directory)


def swaps_of(checkout: str, home: str, pairs: ct.Iterable[str]) -> tuple[Swap, ...]:
    """Return the swaps that a command line names, in the order in which a text takes them.

    Raises TranscriptError for a value of --replace without an equals sign, and for an empty text to replace.
    """
    working_directory = f"{home}/{WORKING_DIRECTORY_IN_THE_HOME}"
    swaps = [
        Swap(checkout, RECORDED_CHECKOUT),
        Swap(home, RECORDED_HOME),
        Swap(project_directory_of(working_directory), RECORDED_PROJECT_DIRECTORY),
    ]
    for pair in pairs:
        old, equals, new = pair.partition("=")
        if not equals:
            raise TranscriptError(f"--replace {pair}: write it as <old>=<new>")
        swaps.append(Swap(old, new))
    if any(not swap.old for swap in swaps):
        raise TranscriptError(
            "--checkout, --home and the <old> of --replace each name a text, and one of them is empty"
        )
    return tuple(swaps)


def records_of(transcript: pathlib.Path) -> list[Record]:
    """Return the records of a transcript. Raises TranscriptError for a file that cannot be read as JSON objects."""
    try:
        with transcript.open(encoding="utf-8") as file:
            lines = list(file)
    except OSError as error:
        raise TranscriptError(f"{transcript}: {error.strerror}") from error
    records: list[Record] = []
    for number, line in enumerate(lines, start=1):
        try:
            record = t.cast("object", json.loads(line))
        except ValueError as error:
            raise TranscriptError(f"{transcript}:{number}: is no JSON: {error}") from error
        if not isinstance(record, dict):
            raise TranscriptError(f"{transcript}:{number}: is no JSON object")
        records.append(t.cast("Record", record))
    return records


def why_dropped(record: Record) -> str | None:
    """Return what a record holds that no history holds, as the report names it, or None for a record that stays."""
    kind = record.get("type")
    if isinstance(kind, str) and kind.startswith(RECORDS_OF_THE_WIRE):
        return "what went over the wire"
    if kind == RECORD_OF_THE_COST:
        return "the cost of the session"
    attachment = record.get("attachment")
    about = t.cast("dict[str, object]", attachment).get("type") if isinstance(attachment, dict) else None
    return "the machine of the recording" if about in RECORDS_ABOUT_THE_MACHINE else None


def with_whole_words(record: Record) -> Record:
    """Return a record whose last prompt, where Claude Code cut it, ends after a whole word."""
    prompt = record.get("lastPrompt")
    if not isinstance(prompt, str) or not prompt.endswith(CUT):
        return record
    whole_words, _, _ = prompt.removesuffix(CUT).rpartition(" ")
    return record | {"lastPrompt": f"{whole_words} {CUT}"}


def as_a_line(record: object) -> str:
    """Return a record as one line of a transcript, as Claude Code writes it."""
    return json.dumps(record, ensure_ascii=False, separators=(",", ":"))


def history_of(records: ct.Iterable[Record], rewriter: Rewriter) -> tuple[list[object], collections.Counter[str]]:
    """Return the records of the history of a transcript, and how many records it held of each dropped kind."""
    parent_of_a_dropped: dict[object, object] = {}
    dropped: collections.Counter[str] = collections.Counter()
    kept: list[Record] = []
    for record in records:
        why = why_dropped(record)
        if why is None:
            kept.append(record)
            continue
        dropped[why] += 1
        if "uuid" in record:
            parent_of_a_dropped[record["uuid"]] = record.get("parentUuid")
    history: list[object] = []
    for record in kept:
        parent = record.get("parentUuid")
        while parent in parent_of_a_dropped:
            parent = parent_of_a_dropped[parent]
        rehung = record | {"parentUuid": parent} if "parentUuid" in record else record
        history.append(rewriter.value(with_whole_words(rehung)))
    return history, dropped


def texts_of(value: object) -> ct.Iterator[str]:
    """Yield each text of a JSON value as JSON decodes it, the keys of its objects among them."""
    if isinstance(value, str):
        yield value
    elif isinstance(value, list):
        for element in t.cast("list[object]", value):
            yield from texts_of(element)
    elif isinstance(value, dict):
        for key, element in t.cast("dict[str, object]", value).items():
            yield key
            yield from texts_of(element)


def what_looks_like_a_machine_or_an_account(history: object, names: ct.Iterable[str]) -> set[str]:
    """Return each piece of a text of a history that may name the machine or the account of the recording.

    The names are those of the login and of the host to look for, in any case.
    """
    patterns = [PATH_OF_A_MACHINE, PROJECT_DIRECTORY_OF_A_MACHINE, MAIL_ADDRESS]
    patterns += [re.compile(rf"{WORD}*{re.escape(name)}{WORD}*", re.IGNORECASE) for name in names]
    return {
        found
        for text in texts_of(history)
        for pattern in patterns
        for found in t.cast("list[str]", pattern.findall(text))
    }


def cost_of(records: ct.Iterable[Record]) -> object:
    """Return the cost in USD that the cost-state record of a transcript holds, or None where it has no such record."""
    return next((record.get("totalCostUSD") for record in records if record.get("type") == RECORD_OF_THE_COST), None)


def main() -> None:
    """Write the history of a transcript and report what was dropped, renamed and left for a person to read."""
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0] if __doc__ else None)
    _ = parser.add_argument("transcript", type=pathlib.Path, help="the transcript that Claude Code kept of the session")
    _ = parser.add_argument("history", type=pathlib.Path, help="the file to write, which a case.yaml names")
    _ = parser.add_argument(
        "--checkout", required=True, help=f"the checkout of the recording, written {RECORDED_CHECKOUT}"
    )
    _ = parser.add_argument("--home", required=True, help=f"the home of the recording, written {RECORDED_HOME}")
    _ = parser.add_argument(
        "--replace", action="append", default=[], metavar="<old>=<new>", help="one more literal swap"
    )
    arguments = parser.parse_args()
    transcript = t.cast("pathlib.Path", arguments.transcript)
    history_file = t.cast("pathlib.Path", arguments.history)
    # Looked up before the history is written: for a user without an entry in the password database the program
    # ends here, and leaves no history without its list.
    names = (pwd.getpwuid(os.getuid()).pw_name, socket.gethostname())
    try:
        pairs = t.cast("list[str]", arguments.replace)
        rewriter = Rewriter(swaps_of(t.cast("str", arguments.checkout), t.cast("str", arguments.home), pairs))
        records = records_of(transcript)
        history, dropped = history_of(records, rewriter)
    except TranscriptError as error:
        sys.exit(f"make-eval-history: {error}")
    _ = history_file.write_text("".join(f"{as_a_line(record)}\n" for record in history), encoding="utf-8")

    print(f"records: {len(records)} read, {len(history)} written to {history_file}")
    for why, count in sorted(dropped.items()):
        print(f"records dropped that hold {why}: {count}")
    print(f"IDs renamed: {len(rewriter.numbers)}")
    cost = cost_of(records)
    if cost is not None:
        print(f"cost of the recorded session, which a run of the case no longer reports as its own: {cost} USD")
    suspects = what_looks_like_a_machine_or_an_account(history, names)
    print(f"texts that look like a machine or an account, to be read before the history is committed: {len(suspects)}")
    for suspect in sorted(suspects):
        print(f"  {suspect}")


if __name__ == "__main__":
    main()

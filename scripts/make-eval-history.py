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
- It drops the two records in which Claude Code told the session about its machine: the environment record, after
  which a resumed agent hears that its working directory moved, and the instructions of the sandbox, which list
  paths of the home of whoever recorded. A record that hung off a dropped one gets the parent of that one.
- It drops the records of what went over the wire, whose type starts with api-request, and the cost-state record,
  since a resume reports the cost that this record holds as its own.
- It refuses a transcript that holds a background command, since a run starts no process of the recording.
- It renames each request, message and tool-use ID to its prefix and 24 digits, the same everywhere, so that a
  call still pairs with its result. The typos hook reads the letters of such an ID as misspelled words.
- It moves the cut of a last-prompt record back to the end of a word. Claude Code keeps a prompt there cut at 200
  characters, also in the middle of a word, which the typos hook reads as a misspelling.

Each --replace swaps one more literal text, for what is private to the machine or the account of the recording,
such as the configuration directory of the run or a mail address. At the end the program lists what the history
still holds that looks like a machine or an account: a path under /home, /run/user or /tmp, a mail address, and
the login name and the host name of the machine that runs the program. A person reads that list before the
history is committed.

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

RECORDS_ABOUT_THE_MACHINE: t.Final = frozenset({"environment", "sandbox_instructions"})

RECORDS_OF_THE_WIRE: t.Final = "api-request"

RECORD_OF_THE_COST: t.Final = "cost-state"

CUT: t.Final = "…"

# In 27 transcripts of Claude Code 2.1.347, every ID of the three kinds was its prefix and 24 letters and digits.
# A shorter or a longer word after such a prefix is a name in code that a session wrote, such as msg_template.
ID: t.Final = re.compile(r"\b(req|msg|toolu)_[A-Za-z0-9]{24}\b")

WORD: t.Final = r'[^\s"\\]'

# A path of the working directory, such as ~/cwd/tmp/notes.md, holds /tmp/ too and names no machine.
PATH_OF_A_MACHINE: t.Final = re.compile(rf"(?<![\w.~/-])/(?:home|run/user|tmp)/{WORD}*")

MAIL_ADDRESS: t.Final = re.compile(r"[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[a-z]{2,}")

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


def swaps_of(checkout: str, home: str, pairs: ct.Iterable[str]) -> tuple[Swap, ...]:
    """Return the swaps that a command line names, in the order in which a text takes them.

    Raises TranscriptError for a value of --replace without an equals sign, and for an empty text to replace.
    """
    swaps = [Swap(checkout, RECORDED_CHECKOUT), Swap(home, RECORDED_HOME)]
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
        text = transcript.read_text(encoding="utf-8")
    except OSError as error:
        raise TranscriptError(f"{transcript}: {error.strerror}") from error
    records: list[Record] = []
    for number, line in enumerate(text.splitlines(), start=1):
        try:
            record = t.cast("object", json.loads(line))
        except ValueError as error:
            raise TranscriptError(f"{transcript}:{number}: is no JSON: {error}") from error
        if not isinstance(record, dict):
            raise TranscriptError(f"{transcript}:{number}: is no JSON object")
        records.append(t.cast("Record", record))
    return records


def background_command(record: Record) -> str | None:
    """Return the ID of the background command whose result a record is, or None for any other record."""
    result = record.get("toolUseResult")
    task = t.cast("dict[str, object]", result).get("backgroundTaskId") if isinstance(result, dict) else None
    return task if isinstance(task, str) else None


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


def history_of(
    records: ct.Sequence[Record], rewriter: Rewriter, where: str
) -> tuple[list[str], collections.Counter[str]]:
    """Return the lines of the history of a transcript, and how many records the transcript held of each dropped kind.

    Raises TranscriptError for a transcript that holds a background command.
    """
    parent_of_a_dropped: dict[object, object] = {}
    dropped: collections.Counter[str] = collections.Counter()
    kept: list[Record] = []
    for number, record in enumerate(records, start=1):
        task = background_command(record)
        if task is not None:
            resumes = "a run resumes no background command of the recording"
            raise TranscriptError(f"{where}:{number}: holds the background command {task}, and {resumes}")
        why = why_dropped(record)
        if why is None:
            kept.append(record)
            continue
        dropped[why] += 1
        if "uuid" in record:
            parent_of_a_dropped[record["uuid"]] = record.get("parentUuid")
    lines: list[str] = []
    for record in kept:
        parent = record.get("parentUuid")
        while parent in parent_of_a_dropped:
            parent = parent_of_a_dropped[parent]
        rehung = record | {"parentUuid": parent} if "parentUuid" in record else record
        lines.append(as_a_line(rewriter.value(with_whole_words(rehung))))
    return lines, dropped


def what_looks_like_a_machine_or_an_account(lines: ct.Iterable[str]) -> set[str]:
    """Return each text of a history that may name the machine or the account of the recording."""
    names = (pwd.getpwuid(os.getuid()).pw_name, socket.gethostname())
    patterns = [PATH_OF_A_MACHINE, MAIL_ADDRESS]
    patterns += [re.compile(rf"{WORD}*{re.escape(name)}{WORD}*", re.IGNORECASE) for name in names]
    return {found for line in lines for pattern in patterns for found in t.cast("list[str]", pattern.findall(line))}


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
    history = t.cast("pathlib.Path", arguments.history)
    try:
        pairs = t.cast("list[str]", arguments.replace)
        rewriter = Rewriter(swaps_of(t.cast("str", arguments.checkout), t.cast("str", arguments.home), pairs))
        records = records_of(transcript)
        lines, dropped = history_of(records, rewriter, str(transcript))
    except TranscriptError as error:
        sys.exit(f"make-eval-history: {error}")
    _ = history.write_text("".join(f"{line}\n" for line in lines), encoding="utf-8")

    print(f"records: {len(records)} read, {len(lines)} written to {history}")
    for why, count in sorted(dropped.items()):
        print(f"records dropped that hold {why}: {count}")
    print(f"IDs renamed: {len(rewriter.numbers)}")
    cost = cost_of(records)
    if cost is not None:
        print(f"cost of the recorded session, which a run of the case no longer reports as its own: {cost} USD")
    suspects = what_looks_like_a_machine_or_an_account(lines)
    print(f"texts that look like a machine or an account, to be read before the history is committed: {len(suspects)}")
    for suspect in sorted(suspects):
        print(f"  {suspect}")


if __name__ == "__main__":
    main()

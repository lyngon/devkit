#!/usr/bin/env python3
"""Run the eval suite of a commit, alone or beside the working tree, and print each case's score.

`compare-evals <base>` runs the suite at a base commit and on the working
tree and prints each case's score at both, and `compare-evals --at <commit>`
runs the suite of one commit and prints one column, named by the abbreviated
hash of the commit. `--plugin` narrows either to the cases of one plugin, and
`--case` to the cases whose name matches a pattern. Before any run, the
program reads from the files of each commit which cases the start selected
there, and it holds each run to them.
A commit is checked out into a clone in a temporary directory, which
borrows the objects of this repository, and so is a commit of the working
tree: its tracked files as they are, and the untracked ones that git does not
ignore. The commit of the working tree is made before either run, so an edit
made while the suite runs reaches neither. In a clone, a copy of its file
stands in place of each symbolic link of the commit that leads to a regular
file, since the shell of a run cannot read through a link that leads out of
the plugins that its case loads, as the link from a skill to a document in
`shared/` does. Every run is `claude plugin eval .` from the root of its
checkout: a model call on the account of whoever runs this, with the report
kept off claude.ai, no baseline arm, and DEFAULT_RUNS runs of each case on
DEFAULT_MODEL unless the start names others. Every run starts the same file
of Claude Code, and the header names its version. The run at a commit that
the start names starts with `devenv shell`, so it gets the commands of that
commit's environment, and the run of the working tree keeps the devenv shell
that this program starts from, which only a comparison needs. A case that
seeds its working directory does so with a script of its own, which runs as
whoever runs this, in every run.
The clones and everything a run writes go in a directory of their own in
XDG_RUNTIME_DIR, and are removed again, all but the trace of each run that
scored below 1.00: a table that is printed keeps a copy of each such
trace in a directory beside it, and names the copy below the table, so that
a failure that a rerun does not repeat can still be read. Before the first
run it refuses an XDG_RUNTIME_DIR that names no directory, and one under
which the sandbox of a run would have no room for its sockets, which would
fail every shell command. A signal that ends a process, such as the SIGTERM
of TaskStop, ends the run that is on and removes that directory before it
ends the program.
Every start has a cost ceiling in USD at list price, DEFAULT_CEILING unless
`--max-cost-usd` names another. Its first run gets it as its own
`--max-cost-usd`, and the run of the working tree gets what the base run
left, or does not start when that is nothing. A start that names no ceiling
while ANTHROPIC_API_KEY is set is a usage error, since such a key pays for
every run in place of the subscription login and no run says so.
Exits 0 when every case that the start selected has a result at every run
of the start, whatever the scores are, since a red case at the base commit is
the point.
The status says nothing about what the table is worth. The table says that
itself: a tool that a suite lacked, an error that ended a run of a case, a
run of a case in which every shell command failed, one in which a shell
command failed on a read-only file system, a case file that a suite failed to
load, a grant that the harness refused, and a suite that the harness cut
short. Exits 1 when a run gave no result for a case that the start selected,
whatever kept the case out of the result, and names the run and the case in a
line below the table and on stderr. A run that gives no result at all or does
not start gave none for each case that the start selected at its commit, and
the table then holds the runs that gave a result with a case, which were paid
for. Exits 1 when no case ran too. Exits 2 for a usage error.
"""

import argparse
import collections
import collections.abc as ct
import contextlib
import dataclasses
import errno
import json
import math
import os
import pathlib
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import types
import typing as t

ENDING_SIGNALS: tuple[int, ...] = (
    signal.SIGHUP,
    signal.SIGINT,
    signal.SIGQUIT,
    signal.SIGUSR1,
    signal.SIGUSR2,
    signal.SIGPIPE,
    signal.SIGALRM,
    signal.SIGTERM,
    signal.SIGSTKFLT,
    signal.SIGXCPU,
    signal.SIGXFSZ,
    signal.SIGVTALRM,
    signal.SIGPROF,
    signal.SIGIO,
    signal.SIGPWR,
    *range(signal.SIGRTMIN, signal.SIGRTMAX + 1),
)
"""The signals that end a process which does not handle them, and that a handler of Python can handle.

They are the signals that signal(7) says end a process or dump its core, but
SIGKILL, which no handler can catch, and the signals of a fault in the process
itself (SIGABRT, SIGBUS, SIGFPE, SIGILL, SIGSEGV, SIGSYS and SIGTRAP), from
which a handler of Python cannot recover.
"""

LONGEST_RUN_TMPDIR: int = 50
"""The most bytes that the TMPDIR of a run may hold.

The sandbox of a run that grants Bash binds a socket at
`<TMPDIR>/claude-eval-XXXXXX/tmp/claude-http-<16 hex digits>.sock`, 57 bytes
past its TMPDIR, and Linux cuts a socket path at 108 bytes. Under a TMPDIR of
52 bytes or more every shell command of the run fails, and the run scores like
any other (measured on Claude Code 2.1.283). Where an external proxy port is
configured, the sandbox also binds `claude-socks-<16 hex digits>.sock`, a byte
longer, which leaves 50 (read from its binary, not measured).
"""

READ_ONLY_FILE_SYSTEM: str = os.strerror(errno.EROFS).lower()

Ceiling = t.NewType("Ceiling", float)
"""An amount in USD at list price that a run of the harness may spend: finite and above 0.

Only `ceiling`, `left_for` and the default make one, so no run gets what the
harness answers without a case: 0, with an empty partial result and status 2,
or a negative number, with status 1 and no result (measured on Claude Code
2.1.332).
"""

DEFAULT_CEILING: Ceiling = Ceiling(25.0)
DEFAULT_RUNS: str = "3"
DEFAULT_MODEL: str = "sonnet"

SYMBOLIC_LINK: str = "120000"
"""The mode that the index of git gives a symbolic link."""

WORKING_TREE_COMMITTER: dict[str, str] = {
    "GIT_AUTHOR_NAME": "compare-evals",
    "GIT_AUTHOR_EMAIL": "compare-evals@localhost",
    "GIT_COMMITTER_NAME": "compare-evals",
    "GIT_COMMITTER_EMAIL": "compare-evals@localhost",
}


class StartError(Exception):
    """A start that cannot give what it was asked for. The message is what the operator reads."""


class EndedBySignal(BaseException):
    """A signal of ENDING_SIGNALS, raised wherever the program is when the signal comes."""

    def __init__(self, number: int) -> None:
        super().__init__(number)
        self.number: int = number


def raise_ended_by_signal(number: int, _frame: types.FrameType | None) -> t.NoReturn:
    """Handle a signal by raising EndedBySignal, as Python handles SIGINT alone by raising KeyboardInterrupt."""
    raise EndedBySignal(number)


@dataclasses.dataclass(frozen=True, slots=True)
class Said:
    """What a run said about its suite as a whole, in the harness's words.

    That is each case file that it failed to load and each entry of
    `--allow-tools` that it refused to grant. The harness says these before
    any case runs, so a run that gives no result has said them too.
    """

    load_failures: tuple[str, ...]
    grant_refusals: tuple[str, ...]


class RunError(StartError):
    """A run that gave no result that this program can read, or that did not start, with what it said before that."""

    def __init__(self, message: str, said: Said) -> None:
        super().__init__(message)
        self.said: Said = said


def eval_directory(plugin: str) -> str:
    """Return the directory that holds the cases of a plugin, a path from the root."""
    return f"plugins/{plugin}/evals"


CASE_DIRECTORY: re.Pattern[str] = re.compile(f"{eval_directory('[^/]+')}/.+")
"""The directory of a case of any plugin, at any depth below the eval directory of the plugin."""

CASE_FILE: str = "prompt.md"

WILDCARDS: ct.Mapping[str, str] = {"*": ".*", "?": "."}
"""The characters of a `--case` pattern that stand for others, each with the regular expression for what it stands for.

The harness matches such a pattern against the whole name of a case, with `*`
for any run of characters and `?` for one, by case, and every other
character stands for itself, a bracket and a brace too (measured on Claude
Code 2.1.347 with 21 patterns). So fnmatch, which reads `[ab]` as a set, does
not serve.
"""


def name_matches(pattern: str, name: str) -> bool:
    """Whether a `--case` pattern matches the name of a case, as the harness matches it."""
    expression = "".join(WILDCARDS.get(character, re.escape(character)) for character in pattern)
    return re.fullmatch(expression, name) is not None


@dataclasses.dataclass(frozen=True, slots=True)
class Selector:
    """Which cases the operator asked for: those of one plugin, those whose name matches a pattern, both or all.

    The words that hand the choice to the harness and the program's own
    answer both come from these two fields, so the two cannot name different
    cases.
    """

    plugin: str | None
    pattern: str | None

    def words(self) -> tuple[str, ...]:
        """Return the options that hand the choice to `claude plugin eval`, none for a start of every case."""
        plugin = () if self.plugin is None else ("--eval-dir", eval_directory(self.plugin))
        pattern = () if self.pattern is None else ("--case", self.pattern)
        return (*plugin, *pattern)

    def selects(self, case: str) -> bool:
        """Whether the operator asked for the case in the directory, a path from the root.

        The name of a case is the last component of its directory. The
        harness takes a `name` in the frontmatter of the prompt before that
        (measured on Claude Code 2.1.347), so under `--case` a case with
        such a name is selected here by another name than the harness runs
        it under.
        """
        in_plugin = self.plugin is None or case.startswith(f"{eval_directory(self.plugin)}/")
        named = self.pattern is None or name_matches(self.pattern, case.rsplit("/", 1)[-1])
        return in_plugin and named


@dataclasses.dataclass(frozen=True, slots=True)
class Suite:
    """What the program reads of one commit, before any run.

    `held` is every directory that holds a CASE_FILE, which is every
    directory that a result of the harness can name. `selected` is the cases
    among them that the start selected, which the run at the commit owes a
    result for. Only `suite_of` makes one.
    """

    held: frozenset[str]
    selected: frozenset[str]


def suite_of(files: ct.Iterable[str], selector: Selector) -> Suite:
    """Return the suite of a commit from the paths of its files, each from the root.

    A case is what `validate-marketplace` and `validate-graders` take as
    one: a directory that matches CASE_DIRECTORY and holds a CASE_FILE, and
    no directory inside a case is a case, such as a workspace that holds a
    file of that name.
    """
    held = frozenset(directory for directory, _, name in (file.rpartition("/") for file in files) if name == CASE_FILE)
    below_evals = {directory for directory in held if CASE_DIRECTORY.fullmatch(directory)}
    cases = {
        directory
        for directory in below_evals
        if below_evals.isdisjoint(str(above) for above in pathlib.PurePosixPath(directory).parents)
    }
    return Suite(held, frozenset(case for case in cases if selector.selects(case)))


@dataclasses.dataclass(frozen=True, slots=True)
class Options:
    """What the operator asked for.

    That is the one commit that the command line names, whether the working
    tree runs too, as head beside that commit as base, the gated tools that
    every run asks the harness to grant, the cases that the start selects,
    the number of runs and the model that every run gets, and what the whole
    start may spend, which is never a word of those options.
    """

    revision: str
    compares: bool
    granted: tuple[str, ...]
    selector: Selector
    eval_options: tuple[str, ...]
    ceiling: Ceiling


@dataclasses.dataclass(frozen=True, slots=True)
class TraceToKeep:
    """The trace of a run that scored below 1.00, where the harness wrote it and where the start keeps a copy.

    The run is numbered from 1, in the order of the runs of its case in the
    result.
    """

    run: int
    score: float
    written: pathlib.Path
    destination: pathlib.Path


@dataclasses.dataclass(frozen=True, slots=True)
class Case:
    """What one eval case did at one commit.

    The notes are what the harness said about the case as a whole, such as a
    gated tool that the case lists and the run did not grant. A grader that
    expects that something did not happen cannot fail in such a run, so the
    score alone is no proof. A run the harness refused or cut short adds its
    reason to the errors, and still counts in the score. A run in which every
    shell command failed adds to the failed shells what the first of them
    said. A grader that failed is listed with the number of runs it failed
    in, in the order the case declares its graders. Each run that scored
    below 1.00 and has a trace has that trace in the kept traces.
    """

    score: float
    runs: int
    notes: tuple[str, ...]
    errors: tuple[str, ...]
    failed_shells: tuple[str, ...]
    read_only_shells: tuple[str, ...]
    failed_graders: ct.Mapping[str, int]
    kept_traces: tuple[TraceToKeep, ...]


@dataclasses.dataclass(frozen=True, slots=True)
class Result:
    """The result of one run of the suite.

    That is its cases by their directory, what the run cost, the harness's
    reason when it cut the suite short, and what the run said about its suite.
    """

    cases: ct.Mapping[str, Case]
    cost_usd: float
    cut_short_reason: str | None
    said: Said


@dataclasses.dataclass(frozen=True, slots=True)
class Column:
    """One column of the table.

    It holds the label of its run, the result of the run at that commit, and
    the cases that the start selected at that commit.

    A result does not say why it lacks a case. A suite that was cut short
    leaves out each case that it did not reach, and a suite leaves out each
    case whose file it failed to load. So the column is held to the selection
    and to no word of the harness. The selection is a floor under the result
    and no filter on it: a result for a case outside the selection keeps its
    row.
    """

    label: str
    result: Result
    selected: frozenset[str]

    def without_result(self) -> list[str]:
        """Return the cases that the start selected at the commit and that the run gave no result for, in order."""
        return sorted(self.selected - self.result.cases.keys())


@dataclasses.dataclass(frozen=True, slots=True)
class Printed:
    """What the program prints.

    That is the header and the table on stdout, and on stderr the error: the
    reason that a run gave no result, when one gave none, and a line for each
    case that the start selected at a run and that the run gave no result
    for. The error is None exactly when there is neither. When a run gave no
    result after another gave one with a case, the lines hold the table of
    the other, which was paid for, and below it what the run without a
    result said, the reason and the lines for its cases.
    """

    lines: tuple[str, ...]
    error: str | None


def value(text: str) -> str:
    """Return a value of an option that reaches `claude plugin eval`, as it stands.

    The harness gets each value as a word of its own, and could read one that
    starts with a dash as an option. No case, model or tool is named by an
    empty word, by one that opens or ends with white space, or by one that
    starts with a dash, so such a value raises argparse.ArgumentTypeError,
    which makes it a usage error. A start then never depends on what the
    harness makes of a value that names nothing, such as the empty word that
    `--model=$MODEL` gives where the variable is not set.
    """
    if not text:
        raise argparse.ArgumentTypeError("a value cannot be empty")
    if text != text.strip():
        raise argparse.ArgumentTypeError(f"a value cannot open or end with white space: {text!r}")
    if text.startswith("-"):
        raise argparse.ArgumentTypeError(f"a value cannot start with a dash: {text!r}")
    return text


def number(text: str) -> str:
    """Return a number of runs as the digits that the harness gets in its place.

    The digits can differ from the text, which may open with white space.
    Raises ValueError for text that is no whole number, and
    argparse.ArgumentTypeError for a number below 1, since no start has
    fewer runs. Both are usage errors.
    """
    runs = int(text)
    if runs < 1:
        raise argparse.ArgumentTypeError(f"a number of runs must be 1 or more: {text!r}")
    return str(runs)


def ceiling(text: str) -> Ceiling:
    """Return the ceiling that `--max-cost-usd` names. Raises as `number` does, for all but a finite number above 0."""
    usd = float(text)
    if not 0 < usd < math.inf:
        raise argparse.ArgumentTypeError(f"a ceiling must be a number above 0: {text!r}")
    return Ceiling(usd)


def plugin_name(text: str) -> str:
    """Return the name of the plugin that `--plugin` names.

    Raises argparse.ArgumentTypeError as `value` does, and for a path, which
    could lead the harness out of `plugins/`.
    """
    name = value(text)
    if "/" in name or name in {".", ".."}:
        raise argparse.ArgumentTypeError(f"a plugin is named by its name, not by a path: {text!r}")
    return name


def parse_arguments(arguments: ct.Sequence[str], environment: ct.Mapping[str, str]) -> Options:
    """Read the command line, and the one variable that decides whether the default ceiling counts.

    The options that reach `claude plugin eval` are named here, and each of
    their values can name a plugin, a case, a model, a tool, a number of
    runs or a ceiling, so that no word of the command line can publish a
    report, move the result this program reads, or leave the harness to
    guess what an empty word means.

    A start that names no ceiling while ANTHROPIC_API_KEY is set to more
    than the empty string is a usage error, so every Options holds a ceiling
    that counts and no later code reads the environment for it.
    """
    # The base comes first: the list of tools takes every word that follows it.
    usage = (
        "%(prog)s (base | --at COMMIT) [-h] [--plugin NAME] [--case GLOB] [--runs N] [--model MODEL]",
        "[--max-cost-usd USD] [--allow-tools TOOL [TOOL ...]]",
    )
    description = (
        "Run the eval suite at a base commit and on the working tree, and print each case's score at both,",
        "or run the suite of one commit alone with --at. Every run is a model call on your account,",
        "and a case that seeds its working directory runs its script as you, in every run.",
    )
    parser = argparse.ArgumentParser(prog="compare-evals", usage=" ".join(usage), description=" ".join(description))
    kind = parser.add_mutually_exclusive_group(required=True)
    _ = kind.add_argument("base", nargs="?", help="the commit to compare the working tree with, such as origin/main")
    _ = kind.add_argument("--at", metavar="COMMIT", help="the one commit to run, without the working tree")
    _ = parser.add_argument("--plugin", type=plugin_name, metavar="NAME", help="run only the cases of the plugin")
    _ = parser.add_argument("--case", type=value, metavar="GLOB", help="run only the cases whose name matches")
    _ = parser.add_argument(
        "--runs", type=number, default=DEFAULT_RUNS, metavar="N", help=f"runs per case, in place of {DEFAULT_RUNS}"
    )
    _ = parser.add_argument(
        "--model", type=value, default=DEFAULT_MODEL, help=f"the model for every case, in place of {DEFAULT_MODEL}"
    )
    _ = parser.add_argument(
        "--max-cost-usd",
        type=ceiling,
        metavar="USD",
        help=f"what the whole start may spend at list price, in place of {DEFAULT_CEILING:g} USD",
    )
    _ = parser.add_argument(
        "--allow-tools",
        action="extend",
        nargs="+",
        type=value,
        default=[],
        metavar="TOOL",
        help="grant gated tools, such as Write, to every case",
    )
    parsed = parser.parse_args(arguments)
    # A namespace types every value as Any; argparse has run each given one through its type.
    at = t.cast("str | None", parsed.at)
    # The group took exactly one of the two.
    revision = t.cast("str", parsed.base) if at is None else at
    plugin, case = t.cast("str | None", parsed.plugin), t.cast("str | None", parsed.case)
    runs, model = t.cast("str", parsed.runs), t.cast("str", parsed.model)
    allow_tools = t.cast("list[str]", parsed.allow_tools)
    named_ceiling = t.cast("Ceiling | None", parsed.max_cost_usd)
    if named_ceiling is None and environment.get("ANTHROPIC_API_KEY"):
        words = (
            "ANTHROPIC_API_KEY is set, and such a key pays for every run in place of the subscription login",
            f"without the run saying so. The default ceiling of {DEFAULT_CEILING:g} USD does not count then,",
            "so name the ceiling of this start with --max-cost-usd",
        )
        parser.error(" ".join(words))
    return Options(
        revision,
        at is None,
        tuple(allow_tools),
        Selector(plugin, case),
        ("--runs", runs, "--model", model),
        named_ceiling or DEFAULT_CEILING,
    )


def git(
    directory: pathlib.Path, *arguments: str, environment: ct.Mapping[str, str] | None = None
) -> subprocess.CompletedProcess[str]:
    """Run git in a directory and hand back its exit status and output, without raising."""
    return subprocess.run(
        ["git", "-C", str(directory), *arguments], env=environment, capture_output=True, text=True, check=False
    )


def commit_of(root: pathlib.Path, revision: str) -> str | None:
    """Return the hash of the commit that a revision names, or None when it names none, such as a file.

    The revision is resolved before it is peeled to a commit, since after
    `:/` a suffix such as `^{commit}` would become part of the text that git
    searches for.
    """
    named = git(root, "rev-parse", "--verify", "--quiet", "--end-of-options", revision)
    if named.returncode != 0:
        return None
    peeled = git(root, "rev-parse", "--verify", "--quiet", f"{named.stdout.strip()}^{{commit}}")
    return peeled.stdout.strip() if peeled.returncode == 0 else None


def files_of(root: pathlib.Path, commit: str) -> list[str]:
    """Return the path of every file of the commit, from the root."""
    return git(root, "ls-tree", "-r", "-z", "--name-only", commit).stdout.split("\0")


def working_tree_commit(root: pathlib.Path, scratch: pathlib.Path) -> str:
    """Return a commit that holds the working tree as git sees it, and that no ref names.

    That is the tracked files as they are now, and the untracked ones that git
    does not ignore. Raises StartError when git cannot build it.
    """
    index = scratch / "index"
    _ = shutil.copyfile(git(root, "rev-parse", "--path-format=absolute", "--git-path", "index").stdout.strip(), index)
    environment = {**os.environ, "GIT_INDEX_FILE": str(index), **WORKING_TREE_COMMITTER}
    added = git(root, "add", "--all", environment=environment)
    tree = git(root, "write-tree", environment=environment) if added.returncode == 0 else added
    made = (
        git(
            root,
            "commit-tree",
            "--no-gpg-sign",
            "-p",
            "HEAD",
            "-m",
            "the working tree",
            tree.stdout.strip(),
            environment=environment,
        )
        if tree.returncode == 0
        else tree
    )
    if made.returncode != 0:
        raise StartError(f"cannot commit the working tree: {made.stderr.strip()}")
    return made.stdout.strip()


def links_to_files(checkout: pathlib.Path) -> list[pathlib.Path]:
    """Return each symbolic link of the checkout's commit that leads to a regular file, by its path in the checkout."""
    entries = git(checkout, "ls-files", "--stage", "-z").stdout.split("\0")
    links = (
        checkout / path
        for fields, _, path in (entry.partition("\t") for entry in entries)
        if fields.split(" ")[0] == SYMBOLIC_LINK
    )
    return [link for link in links if link.is_file()]


def clone_of(root: pathlib.Path, commit: str, path: pathlib.Path) -> pathlib.Path:
    """Check out the commit at the path, in a repository of its own, and return the path.

    The repository borrows the objects of the root's, and goes with the
    directory that holds it.

    The checkout holds a copy of its file, with the content and the mode of
    the file, in place of each symbolic link of the commit that leads to a
    regular file. To the shell of a run, a checkout holds the plugins that
    the case loads and nothing else, so in a checkout that keeps its links,
    `cat` on the link from a skill to a document in `shared/` says `No such
    file or directory` (issue 349, measured in one run on Claude Code
    2.1.347). A link that leads to no regular file, such as one whose file
    the commit lacks or one to a directory, stays the link that the commit
    holds.

    Entering the environment of the commit writes its git hook shims into the
    hooks of the repository that holds the checkout. Before 7e4605f the
    baseline had them name the checkout by its absolute path, so in a
    worktree of the root's repository they would outlive the checkout and
    fail every commit of the root's clone. In a repository of its own they go
    with it.
    """
    cloned = subprocess.run(
        ["git", "clone", "--quiet", "--shared", "--no-checkout", "--", str(root), str(path)],
        capture_output=True,
        text=True,
        check=False,
    )
    checked = git(path, "checkout", "--quiet", "--detach", commit) if cloned.returncode == 0 else cloned
    if checked.returncode != 0:
        raise StartError(f"cannot check out {commit}: {checked.stderr.strip()}")
    for link in links_to_files(path):
        file = link.resolve()
        link.unlink()
        _ = shutil.copy(file, link)
    return path


def without_nix_shell(environment: ct.Mapping[str, str]) -> dict[str, str]:
    """Return the environment with the entries of its PATH that lie in the Nix store left out.

    A Nix shell, such as the devenv shell of the working tree that this
    program starts from, puts the directories of its commands in the store,
    and the system keeps its own in profiles outside it. A run that enters the
    environment of another commit then finds that commit's commands and the
    system's, and none that only the working tree has.
    """
    store = environment.get("NIX_STORE", "/nix/store").rstrip("/") + "/"
    kept = [entry for entry in environment.get("PATH", "").split(os.pathsep) if not entry.startswith(store)]
    return {**environment, "PATH": os.pathsep.join(kept)}


@dataclasses.dataclass(frozen=True, slots=True)
class Launcher:
    """How a run starts the harness.

    That is the words in front of its options, what an error calls them, and
    the environment that the run starts in.
    """

    name: str
    words: tuple[str, ...]
    environment: ct.Mapping[str, str]


@dataclasses.dataclass(frozen=True, slots=True)
class SuiteRun:
    """One run of the harness that a start asks for, with its commit checked out.

    The label names the run in its column, its messages, its trace directory
    and its cost, and the header is its line of the header. The suite is
    what the program read of the commit that the checkout holds, for head
    the commit of the working tree. The checkout is the output directory of
    the run too.
    """

    label: str
    header: str
    suite: Suite
    checkout: pathlib.Path
    launcher: Launcher


def runtime_directory(environment: ct.Mapping[str, str]) -> pathlib.Path:
    """Return the directory that the scratch directory goes in, which XDG_RUNTIME_DIR names.

    Raises StartError when the variable names no directory by its absolute
    path.
    """
    runtime = environment.get("XDG_RUNTIME_DIR", "")
    path = pathlib.Path(runtime)
    if path.is_absolute() and path.is_dir():
        return path
    said = f"is {runtime}, no absolute path of a directory" if runtime else "is not set"
    words = (
        f"the sandbox of each run goes in XDG_RUNTIME_DIR, which {said}, since on Claude Code 2.1.321 and later",
        "no shell command of a run whose sandbox lies under /tmp, /var/tmp, /dev/shm or /run/shm can write",
        "(issue 161). Start compare-evals with XDG_RUNTIME_DIR set to a directory of yours outside those,",
        f"such as /run/user/{os.getuid()}.",
    )
    raise StartError(" ".join(words))


@contextlib.contextmanager
def scratch_directory() -> ct.Generator[pathlib.Path]:
    """Yield a directory of its own in the runtime directory, and remove it on the way out with ENDING_SIGNALS held.

    Raises StartError as runtime_directory does.
    """
    scratch = tempfile.TemporaryDirectory(prefix="compare-evals-", dir=runtime_directory(os.environ), delete=False)
    try:
        yield pathlib.Path(scratch.name)
    finally:
        mask_before = signal.pthread_sigmask(signal.SIG_BLOCK, ENDING_SIGNALS)
        try:
            scratch.cleanup()
        finally:
            _ = signal.pthread_sigmask(signal.SIG_SETMASK, mask_before)


def run_temporary(scratch: pathlib.Path) -> pathlib.Path:
    """Return the TMPDIR of a run: a directory in the scratch directory, so that the run's sandbox goes with it."""
    return scratch / "tmp"


def traces_directory(scratch: pathlib.Path) -> pathlib.Path:
    """Return the directory that keeps the traces of the runs below 1.00, beside the scratch directory, which goes."""
    return scratch.with_name(f"{scratch.name}-traces")


def check_room_for_sandbox(scratch: pathlib.Path) -> None:
    """Raise StartError when the TMPDIR of a run is too long for the sockets of its sandbox."""
    temporary = run_temporary(scratch)
    length = len(os.fsencode(temporary))
    if length <= LONGEST_RUN_TMPDIR:
        return
    started_with = scratch.parent
    longest_start = LONGEST_RUN_TMPDIR - (length - len(os.fsencode(started_with)))
    words = (
        f"each run would get the TMPDIR {temporary}, {length} bytes long,",
        f"and the sandbox of a run has room for its sockets only under a TMPDIR of at most {LONGEST_RUN_TMPDIR} bytes,",
        "without which every shell command of the run fails.",
        f"Start compare-evals with an XDG_RUNTIME_DIR of at most {longest_start} bytes,",
        f"such as /run/user/{os.getuid()}.",
    )
    raise StartError(" ".join(words))


def run_suite(run: SuiteRun, scratch: pathlib.Path, options: Options, may_spend: Ceiling) -> Result:
    """Run the suite of a checkout under a ceiling and read its result.

    The run gets the selection and the options that the operator asked for,
    and `--allow-tools` only when the operator named a tool. The list of
    tools comes last, since it takes every word that follows it.

    The harness prints the progress of a run only when no `--json` names a
    file for the result, so the result is read from the output directory
    instead. All that the run prints goes to stderr as it comes. The trace of
    a run that ended well outlives the run only under `--keep-temp`, which
    keeps the sandbox of every run, so the run gets a temporary directory
    inside the scratch directory and the sandboxes go with it.

    A run that found no case writes no result, and is read as a result
    without a case. Raises RunError, with what the run said about its suite,
    when any other run writes no result that this program can read. The exit
    status of `claude` alone does not decide that: it is 1 for a case below
    the threshold too.
    """
    temporary = run_temporary(scratch)
    temporary.mkdir(exist_ok=True)
    command = [*run.launcher.words, "plugin", "eval", ".", "--output-dir", str(run.checkout), "--keep-temp"]
    command += ["--no-publish", "--ablation", "none", "--trust-plugin", "--scaffold"]
    command += [*options.selector.words(), *options.eval_options]
    command += ["--max-cost-usd", repr(may_spend)]
    if options.granted:
        command += ["--allow-tools", *options.granted]
    print(f"compare-evals: running the suite at {run.label}", file=sys.stderr)
    progress: list[str] = []
    with subprocess.Popen(
        command,
        cwd=run.checkout,
        env={**run.launcher.environment, "TMPDIR": str(temporary)},
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        encoding="utf-8",
        errors="replace",
        process_group=0,
    ) as harness:
        try:
            # A pipe of text, which the type of the attribute cannot say.
            for line in t.cast("ct.Iterable[str]", harness.stdout or ()):
                print(line, end="", file=sys.stderr)
                progress.append(line.rstrip("\n"))
        except BaseException:
            os.killpg(harness.pid, signal.SIGKILL)
            raise
    said = Said(load_failures_in(run.checkout, progress), grant_refusals_in(progress))
    result = run.checkout / "aggregate-result.json"
    data: object
    if result.is_file():
        try:
            data = t.cast("object", json.loads(result.read_text()))
        except json.JSONDecodeError as error:
            raise RunError(f"the result at {run.label} is not JSON: {error}", said) from error
    elif found_no_case(progress, harness.returncode):
        data = {"cases": [], "costUsd": 0.0, "partial": False}
    else:
        ended = how_it_ended(run.launcher.name, harness.returncode)
        raise RunError(f"the eval run at {run.label} wrote no result ({ended})", said)
    return parse_result(data, run.label, progress, said, traces_directory(scratch) / run.label)


def how_it_ended(name: str, status: int) -> str:
    """Say how a process that this program started ended, from the status that subprocess gives it."""
    if status >= 0:
        return f"{name} exited with status {status}"
    try:
        ended_by = signal.Signals(-status).name
    except ValueError:
        ended_by = str(-status)
    return f"{name} was ended by signal {ended_by}"


def found_no_case(progress: ct.Iterable[str], status: int) -> bool:
    """Whether a run that wrote no result said that it found no case.

    That is no case in its suite, or none that the filter matches and that
    loads. The harness writes no result then, as it does when it dies, and
    only its words and its exit status tell the two apart (measured on Claude
    Code 2.1.283). It exits with status 1 and says `No eval cases found`,
    unless a case file failed to load: then it prints the summary of a suite
    in which no case ran, which opens with `0 case(s)`. A suite that it ended
    before its first case finished prints that summary too, marked partial,
    and exits with another status. When the words change, a commit without a
    case counts as a run that died.
    """
    return status == 1 and any(line.startswith(("No eval cases found", "0 case(s) ")) for line in progress)


def notes_about(name: str, progress: ct.Iterable[str]) -> tuple[str, ...]:
    """Return what the run said about a case as a whole, in the harness's own words.

    These are its lines that open with two spaces, the name of the case and a
    colon (measured on Claude Code 2.1.283), which is how it names a gated
    tool that the case lists and the run did not grant. None of the words that
    follow are read, so a line that the harness words anew is still found.
    """
    opening = f"  {name}: "
    return tuple(line.removeprefix(opening) for line in progress if line.startswith(opening))


def load_failures_in(checkout: pathlib.Path, progress: ct.Iterable[str]) -> tuple[str, ...]:
    """Return what the run said about each case file of the checkout that it failed to load.

    The words are the harness's from the path of the case on, which is given
    from the root.

    The harness leaves such a case out of its result and names it in a line
    of its own: a cross, a space, the absolute path without symbolic links of
    the directory of the case, or of its case.yaml where it has one, a colon
    and the error (measured on Claude Code 2.1.283). The checkout is gone when
    the table is read, so its path is dropped. None of the words after it
    are read.
    """
    opening = f"✗ {checkout.resolve()}/"
    return tuple(line.removeprefix(opening) for line in progress if line.startswith(opening))


def grant_refusals_in(progress: ct.Iterable[str]) -> tuple[str, ...]:
    """Return what the run said about each entry of `--allow-tools` that it refused to grant.

    The words are the harness's from the option on.

    The harness names such an entry in a line of its own that opens with a
    cross, a space and `--allow-tools:`, and the runs go on without the tool
    (measured on Claude Code 2.1.283). None of the words after the option are
    read.
    """
    opening = "✗ --allow-tools: "
    return tuple(line.removeprefix("✗ ") for line in progress if line.startswith(opening))


def json_field(value: object, key: str) -> object:
    """Return the member of a JSON object under the key, as indexing the object does.

    Raises KeyError for a key that the object lacks, and TypeError for a value that is no object.
    """
    if not isinstance(value, dict):
        raise TypeError(f"a {type(value).__name__} where an object belongs")
    # The keys of a JSON object are strings.
    return t.cast("dict[str, object]", value)[key]


def json_array(value: object) -> list[object]:
    """Return the items of a JSON array. Raises TypeError for a value that is no array."""
    if not isinstance(value, list):
        raise TypeError(f"a {type(value).__name__} where an array belongs")
    return t.cast("list[object]", value)


def json_number(value: object) -> float:
    """Return a JSON number, or a string of one, as float() reads it.

    Raises TypeError for a value of another type, and ValueError for a string that is no number.
    """
    if not isinstance(value, int | float | str):
        raise TypeError(f"a {type(value).__name__} where a number belongs")
    return float(value)


def blocks_in(event: object) -> list[dict[str, object]]:
    """Return the blocks of the message that an event of a trace holds, or none for an event without one."""
    message = t.cast("dict[str, object]", event).get("message") if isinstance(event, dict) else None
    content = t.cast("dict[str, object]", message).get("content") if isinstance(message, dict) else None
    if not isinstance(content, list):
        return []
    return [t.cast("dict[str, object]", block) for block in t.cast("list[object]", content) if isinstance(block, dict)]


def shell_results(trace: str) -> list[dict[str, object]]:
    """Return the result of each call of the shell tool in the trace of a run, in the order of the trace.

    A run without a trace has none. Its result names the empty path: a run
    that never started, such as one whose seed script failed (measured on
    Claude Code 2.1.283). Raises OSError for a trace that cannot be read, and
    ValueError for a line that is no JSON.
    """
    if not trace:
        return []
    calls: set[object] = set()
    results: list[dict[str, object]] = []
    for line in pathlib.Path(trace).read_text(encoding="utf-8").splitlines():
        for block in blocks_in(t.cast("object", json.loads(line))):
            if block.get("type") == "tool_use" and block.get("name") == "Bash":
                calls.add(block.get("id"))
            elif block.get("type") == "tool_result" and block.get("tool_use_id") in calls:
                results.append(block)
    return results


def text_of(result: ct.Mapping[str, object]) -> str:
    """Return what a call of the shell tool said, as text, which JSON spells for content of another shape."""
    content = result.get("content")
    return content if isinstance(content, str) else json.dumps(content)


def failed_shell(results: ct.Sequence[ct.Mapping[str, object]]) -> str | None:
    """Return the last line of what the first shell command of a run said, when every one of them failed.

    It is None for a run without a shell command and for one in which a
    shell command worked.

    When the sandbox of a run cannot start, every call of the shell tool
    fails before its command starts, and the run scores like any other
    (measured on Claude Code 2.1.283, issue 130). A command that ran and
    failed is marked `is_error` too, so only the words tell the two apart,
    and the last line is the one that names the failure.
    """
    if not results or any(result.get("is_error") is not True for result in results):
        return None
    return text_of(results[0]).strip().rsplit("\n", 1)[-1]


def read_only_shell(results: ct.Sequence[ct.Mapping[str, object]]) -> str | None:
    """Return the first line in which a failed shell command of a run named a read-only file system, or None.

    On Claude Code 2.1.321 and 2.1.325, a run whose sandbox lies under
    `/tmp` gets its home and temp directory bound read-only, so its shell
    commands read and every write fails, and the run scores like any other
    (issue 161).
    """
    for result in results:
        if result.get("is_error") is not True:
            continue
        for line in text_of(result).splitlines():
            if READ_ONLY_FILE_SYSTEM in line.lower():
                return line.strip()
    return None


def parse_result(data: object, label: str, progress: ct.Sequence[str], said: Said, keep_in: pathlib.Path) -> Result:
    """Turn what a run of `claude plugin eval` wrote and said into a Result.

    That is the result it wrote, the trace of each run that the result
    names, what it said about each case in its progress and what it said
    about its suite. The result is narrowed here, once. Raises RunError when
    it has another shape than the one this program was written against, and
    when a trace cannot be read.
    """
    if not isinstance(data, dict):
        raise RunError(f"the result at {label} is not a JSON object", said)
    # The keys of a JSON object are strings.
    fields = t.cast("dict[str, object]", data)
    cases = fields.get("cases")
    if not isinstance(cases, list):
        schema = fields.get("schemaVersion")
        raise RunError(f"the result at {label} has no list 'cases' (schemaVersion {schema})", said)
    parsed: dict[str, Case] = {}
    try:
        for entry in t.cast("list[object]", cases):
            runs = json_array(json_field(json_field(entry, "arms"), "with"))
            verdicts = [
                (str(json_field(grader, "name")), bool(json_field(grader, "passed")))
                for run in runs
                for grader in json_array(json_field(run, "graders"))
            ]
            failures = {name: verdicts.count((name, False)) for name, _ in verdicts}
            directory = str(json_field(entry, "dir"))
            traces = [str(json_field(run, "tracePath")) for run in runs]
            scores = [json_number(json_field(run, "score")) for run in runs]
            shells = [shell_results(trace) for trace in traces]
            parsed[directory] = Case(
                score=json_number(json_field(json_field(entry, "aggregates"), "score")),
                runs=len(runs),
                notes=notes_about(str(json_field(entry, "name")), progress),
                errors=tuple(str(json_field(run, "error")) for run in runs if json_field(run, "error") is not None),
                failed_shells=tuple(line for results in shells if (line := failed_shell(results)) is not None),
                read_only_shells=tuple(line for results in shells if (line := read_only_shell(results)) is not None),
                failed_graders={name: count for name, count in failures.items() if count > 0},
                kept_traces=tuple(
                    TraceToKeep(run, score, pathlib.Path(trace), keep_in / directory / f"run-{run}.jsonl")
                    for run, (score, trace) in enumerate(zip(scores, traces, strict=True), start=1)
                    if score < 1 and trace
                ),
            )
        return Result(
            cases=parsed,
            cost_usd=json_number(json_field(fields, "costUsd")),
            cut_short_reason=str(json_field(fields, "partialReason")) if json_field(fields, "partial") else None,
            said=said,
        )
    except (OSError, json.JSONDecodeError) as error:
        raise RunError(f"the trace of a run at {label} cannot be read: {error}", said) from error
    except (KeyError, TypeError, ValueError) as error:
        raise RunError(f"the result at {label} holds a field this program cannot read: {error!r}", said) from error


def keep_traces(*results: Result) -> None:
    """Copy the trace of each run below 1.00 of the results to the place that the table names."""
    for result in results:
        for case in result.cases.values():
            for trace in case.kept_traces:
                trace.destination.parent.mkdir(parents=True, exist_ok=True)
                _ = shutil.copyfile(trace.written, trace.destination)


def counted(number: int, noun: str) -> str:
    """Return a number with its noun, in the plural unless the number is 1."""
    return f"{number} {noun}" if number == 1 else f"{number} {noun}s"


def cell(column: Column, name: str) -> str:
    """Return one cell of the table."""
    case = column.result.cases.get(name)
    if case is None:
        return "no result" if name in column.selected else "-"
    counts = [counted(case.runs, "run")]
    if case.notes:
        counts.append(counted(len(case.notes), "note"))
    if case.errors:
        counts.append(counted(len(case.errors), "error"))
    if case.failed_shells:
        counts.append(counted(len(case.failed_shells), "failed shell"))
    if case.read_only_shells:
        counts.append(counted(len(case.read_only_shells), "read-only shell"))
    return f"{case.score:.2f} ({', '.join(counts)})"


def reasons(case: Case) -> list[str]:
    """Return what stands behind a score."""
    return [
        *case.notes,
        *(f"run error: {error}" for error in dict.fromkeys(case.errors)),
        *(
            f"every shell command failed in {count} of {case.runs} runs, the first ending in: {shell}"
            for shell, count in collections.Counter(case.failed_shells).items()
        ),
        *(
            f"a shell command could not write in {count} of {case.runs} runs, the first saying: {line}"
            for line, count in collections.Counter(case.read_only_shells).items()
        ),
        *(f"grader {name} failed in {count} of {case.runs} runs" for name, count in case.failed_graders.items()),
        *(
            f"run {trace.run} of {case.runs} scored {trace.score:.2f}, and its trace is kept at {trace.destination}"
            for trace in case.kept_traces
        ),
    ]


def about_suite(label: str, said: Said, cut_short_reason: str | None = None) -> list[str]:
    """Return what the run at a commit said about its suite as a whole.

    That is each case file that it failed to load, each entry of
    `--allow-tools` that it refused to grant, and the reason it was cut
    short. The first and the last say why a case has no result, in the
    harness's words, and a refused grant leaves a run without a tool that
    the header names.
    """
    run = f"the eval run at {label}"
    lines = [f"{run} failed to load {failure}" for failure in said.load_failures]
    lines += [f"{run} said {refusal}" for refusal in said.grant_refusals]
    if cut_short_reason is not None:
        lines.append(f"{run} was cut short ({cut_short_reason})")
    return lines


def gave_no_result(label: str, cases: ct.Iterable[str]) -> list[str]:
    """Return the line that fails a start, for each case that the start selected at a run and has no result for."""
    return [f"the eval run at {label} gave no result for {case}" for case in cases]


def about_column(column: Column) -> list[str]:
    """Return the lines of one run below the table: what it said about its suite, then its cases without a result."""
    said = about_suite(column.label, column.result.said, column.result.cut_short_reason)
    return [*said, *gave_no_result(column.label, column.without_result())]


def report(columns: ct.Sequence[Column], without_column: ct.Sequence[str] = ()) -> list[str]:
    """Return the lines of the report.

    They are the table, with a column for each run that gave a result and a
    row for each case that such a run gave a result for or that the start
    selected at its commit, the lines of each of those runs, the lines about
    the runs that gave no result, what stands behind each score, and what
    the runs that gave a result cost.
    """
    names = sorted({name for column in columns for name in (*column.result.cases, *column.selected)})
    header = ("case", *(column.label for column in columns))
    rows = [header, *((name, *(cell(column, name) for column in columns)) for name in names)]
    widths = [max(len(row[index]) for row in rows) for index in range(len(header))]
    lines = ["  ".join(text.ljust(width) for text, width in zip(row, widths, strict=True)).rstrip() for row in rows]
    about_suites = [*(line for column in columns for line in about_column(column)), *without_column]
    behind = [
        f"{name} at {column.label}: {reason}"
        for name in names
        for column in columns
        if (case := column.result.cases.get(name)) is not None
        for reason in reasons(case)
    ]
    for block in (about_suites, behind):
        if block:
            lines += ["", *block]
    costs = ", ".join(f"{column.label} {column.result.cost_usd:.2f} USD" for column in columns)
    return [*lines, "", f"cost: {costs}"]


def repository_root() -> pathlib.Path:
    """Return the root of the repository that this program runs in. Raises StartError outside one."""
    toplevel = git(pathlib.Path.cwd(), "rev-parse", "--show-toplevel")
    if toplevel.returncode != 0:
        raise StartError("not inside a git repository")
    return pathlib.Path(toplevel.stdout.strip())


def check_working_tree_shell(root: pathlib.Path) -> None:
    """Raise StartError unless this program runs in the devenv shell of the working tree, which a head run keeps."""
    shell = os.environ.get("DEVENV_ROOT")
    if not shell or pathlib.Path(shell).resolve() != root.resolve():
        where = f"the devenv shell of {shell}" if shell else "a shell without devenv"
        raise StartError(f"start compare-evals from the devenv shell of the working tree {root}, not from {where}")


def harness_version(harness: str) -> str:
    """Return what the harness at the path prints for `--version`, such as `2.1.325 (Claude Code)`.

    Raises StartError when it fails or prints nothing.
    """
    said = subprocess.run([harness, "--version"], stdin=subprocess.DEVNULL, capture_output=True, text=True, check=False)
    version = said.stdout.strip()
    if said.returncode == 0 and version:
        return version
    cannot = f"cannot read the version of Claude Code from {harness}"
    if said.returncode == 0:
        raise StartError(f"{cannot}: --version printed nothing")
    stderr = said.stderr.strip()
    raise StartError(f"{cannot}: {how_it_ended('--version', said.returncode)}" + (f": {stderr}" if stderr else ""))


def launchers() -> tuple[str, Launcher, Launcher]:
    """Return the version of the harness, how a run enters the shell of its commit, and how a run keeps this shell.

    Every run starts the same file, the one that `claude` on the PATH leads
    to now, without symbolic links. Raises StartError without `claude` or
    `devenv` on the PATH, and when the harness gives no version.
    """
    claude, devenv = shutil.which("claude"), shutil.which("devenv")
    if claude is None:
        raise StartError("claude is not on the PATH")
    if devenv is None:
        raise StartError("devenv is not on the PATH")
    harness = str(pathlib.Path(claude).resolve())
    in_commit_shell = Launcher("devenv shell", (devenv, "shell", "--", harness), without_nix_shell(os.environ))
    return harness_version(harness), in_commit_shell, Launcher("claude", (harness,), os.environ)


def suite_runs(
    options: Options, root: pathlib.Path, scratch: pathlib.Path, in_commit_shell: Launcher, in_this_shell: Launcher
) -> tuple[SuiteRun, ...]:
    """Return the runs of the start in the order they start, each with its commit checked out in the scratch directory.

    A start of one commit gives one run, labelled with the abbreviated hash
    of the commit. A comparison gives `base` and `head`, and makes the commit
    of the working tree before either clone, so an edit made while a run is
    on reaches neither. Each run holds the suite of its commit, read from
    the files of the commit before the first run. Raises StartError for a
    revision that names no commit and when a commit cannot be checked out,
    and for a comparison outside the devenv shell of the working tree and
    when git cannot commit the working tree.
    """
    commit = commit_of(root, options.revision)
    if commit is None:
        raise StartError(f"'{options.revision}' names no commit")
    named = commit if options.revision == commit else f"{commit} ({options.revision})"

    def run_of(label: str, header: str, holds: str, launcher: Launcher) -> SuiteRun:
        suite = suite_of(files_of(root, holds), options.selector)
        return SuiteRun(label, header, suite, clone_of(root, holds, scratch / label), launcher)

    if not options.compares:
        label = git(root, "rev-parse", "--short", commit).stdout.strip()
        return (run_of(label, f"at: {named}", commit, in_commit_shell),)
    check_working_tree_shell(root)
    head = git(root, "rev-parse", "HEAD").stdout.strip()
    uncommitted = " with uncommitted changes" if git(root, "status", "--porcelain").stdout.strip() else ""
    tree = working_tree_commit(root, scratch)
    return (
        run_of("base", f"base: {named}", commit, in_commit_shell),
        run_of("head", f"head: {head}{uncommitted}", tree, in_this_shell),
    )


def left_for(run: SuiteRun, whole: Ceiling, done: ct.Sequence[Column]) -> Ceiling:
    """Return what the results so far left of the ceiling of the start for the run.

    The amount alone decides, never the harness's reason: the harness checks
    its ceiling before each run of a case, so a result can cost more than
    its ceiling, and one that spent it all need not be partial (measured on
    Claude Code 2.1.332). Raises RunError when 0 or less is left, with what
    one run of a case cost on average in the last result.
    """
    left = whole - sum(column.result.cost_usd for column in done)
    if left > 0:
        return Ceiling(left)
    before = done[-1]
    result = before.result
    runs = sum(case.runs for case in result.cases.values())
    spent = f"the eval run at {before.label} cost {result.cost_usd:.2f} USD"
    lines = [f"the eval run at {run.label} did not start: {spent}, and the ceiling of this start is {whole:g} USD"]
    if runs:
        mean = f"a run of a case cost {result.cost_usd / runs:.2f} USD on average at {before.label}"
        of = f"{counted(runs, 'run')} of {counted(len(result.cases), 'case')}"
        lines.append(f"{mean} ({of}), and a start under a higher ceiling pays for every case again")
    raise RunError("\n".join(lines), Said((), ()))


def run_start(options: Options) -> Printed:
    """Run each suite run of the start in order under its ceiling, and return what to print.

    A run that gave no result for a case that the start selected does not
    end the loop: the next run still starts, and the start fails at its end.
    The loop ends at the first run that gives no result at all or does not
    start, and no later run starts, which spares its cost. The table then
    holds the runs that gave a result, which were paid for, and below it what
    the other run said, the reason, and each case that the start selected at
    a run without a result. Each table keeps the trace of each run below
    1.00 of the results it holds, beside the scratch directory, and names
    where.

    Raises StartError outside a git repository, without `claude` or `devenv`
    on the PATH, when the harness gives no version, for an XDG_RUNTIME_DIR
    that names no directory or is too long, as `suite_runs` does, and when
    no result holds a case, with what the runs said about their suites and
    each case that the start selected. Raises it too when a result names a
    case that its commit does not hold. The cases of a commit are read from
    the paths of its files, so such a result means that the program reads
    the harness wrongly, and no table it prints could be trusted.
    """
    root = repository_root()
    version, in_commit_shell, in_this_shell = launchers()
    columns: list[Column] = []
    stopped: RunError | None = None
    with scratch_directory() as scratch:
        check_room_for_sandbox(scratch)
        runs = suite_runs(options, root, scratch, in_commit_shell, in_this_shell)
        for run in runs:
            try:
                result = run_suite(run, scratch, options, left_for(run, options.ceiling, columns))
            except RunError as error:
                stopped = error
                break
            not_held = sorted(result.cases.keys() - run.suite.held)
            if not_held:
                where = f"the result at {run.label} names the case {not_held[0]}"
                raise StartError(f"{where}, which holds no {CASE_FILE} at its commit")
            columns.append(Column(run.label, result, run.suite.selected))
        without_column = runs[len(columns) :]
        said_before_stop, reason = (
            ([], []) if stopped is None else (about_suite(without_column[0].label, stopped.said), [str(stopped)])
        )
        never_ran = [line for run in without_column for line in gave_no_result(run.label, sorted(run.suite.selected))]
        failures = [
            *(line for column in columns for line in gave_no_result(column.label, column.without_result())),
            *never_ran,
        ]
        if not any(column.result.cases for column in columns):
            why = reason or ["no eval case ran at " + " or at ".join(run.label for run in runs)]
            said = [
                line
                for column in columns
                for line in about_suite(column.label, column.result.said, column.result.cut_short_reason)
            ]
            raise StartError("\n".join([*why, *said, *said_before_stop, *failures]))
        keep_traces(*(column.result for column in columns))
    header = [run.header for run in runs]
    header += [f"claude: {version}", f"granted tools: {', '.join(options.granted) or 'none'}"]
    header += [f"ceiling: {options.ceiling:g} USD", ""]
    lines = report(columns, [*said_before_stop, *reason, *never_ran])
    return Printed((*header, *lines), "\n".join([*reason, *failures]) or None)


def print_start(arguments: ct.Sequence[str]) -> int:
    """Print what the start gives and return the exit status.

    The status is 0 when every run of the start gave a result for every
    case that the start selected at its commit. It is 1 when a run gave none
    for such a case, as a run does that gave no result at all or did not
    start, after the table of the runs that gave a result, and when no case
    ran. A usage error leaves through argparse with status 2.
    """
    options = parse_arguments(arguments, os.environ)
    try:
        printed = run_start(options)
    except StartError as error:
        printed = Printed((), str(error))
    if printed.lines:
        print("\n".join(printed.lines), flush=True)
    if printed.error is None:
        return 0
    print(f"compare-evals: {printed.error}", file=sys.stderr)
    return 1


def main(arguments: ct.Sequence[str]) -> int:
    """Return the status of print_start, unless a signal ends the program first.

    A signal that the program ignores, as Python ignores SIGPIPE and SIGXFSZ
    and nohup ignores SIGHUP, stays ignored.
    """
    for number in ENDING_SIGNALS:
        if signal.getsignal(number) in (signal.SIG_DFL, signal.default_int_handler):
            _ = signal.signal(number, raise_ended_by_signal)
    try:
        return print_start(arguments)
    except EndedBySignal as ended:
        _ = signal.signal(ended.number, signal.SIG_DFL)
        signal.raise_signal(ended.number)
        return 128 + ended.number


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

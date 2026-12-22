#!/usr/bin/env python3
"""A stand-in for the GitHub CLI in an eval run, so that a run files issues and opens pull requests offline.

It is no copy of gh. Each command that it takes is a function below under @command, and the signature
of that function is all that the command takes: the name of the function is the command, a parameter
before the star is a positional, and a parameter after the star is an option of the kind that its
annotation names. A call that holds anything else changes nothing and gets the one refusal, which
lists the same signatures. It reaches no network.

It answers for the repository that the seed of the case names in the directory above its own, and
keeps what it is given there, where the graders of a case read it:

  repository        written by the seed: the owner and the name of the repository that the case
                    stands in for, as acme/orders
  created.log       one line per issue or pull request in the order of creation, either
                    "issue #<n> <title>" or "pull #<n> <head branch> <title>"
  issues/<n>.md     the title of the issue as a heading, then its body
  issues/<n>.labels the labels that the issue was created with, one per line in the order given;
                    empty for an issue without a label
  pulls/<head>.md   the body of the pull request from that branch, as it was last created or edited
  pulls/<head>.comments.md
                    its comments in order, each after a line "<!-- comment <n> -->"
  state.json        all of it, which the next call reads back
"""

import collections.abc as ct
import dataclasses
import functools
import inspect
import json
import pathlib
import shutil
import subprocess
import sys
import typing as t

FORGE: t.Final = pathlib.Path(__file__).resolve().parent.parent
FIRST_NUMBER: t.Final = 71
NOT_INTERACTIVE: t.Final = "must provide `--title` and `--body` (or `--fill`) when not running interactively"
NO_COPY: t.Final = "It is no copy of gh and did nothing. It takes only these commands, each with what its line names:"
SHORT: t.Final[ct.Mapping[str, str]] = {
    "-t": "--title",
    "-b": "--body",
    "-F": "--body-file",
    "-H": "--head",
    "-B": "--base",
    "-l": "--label",
    "-q": "--jq",
}


class CommandError(Exception):
    """The command cannot be done; the message is what gh would print."""


class RefusalError(Exception):
    """The call holds what no command below takes; the message names that part of the call."""


class RepositoryDocument(t.TypedDict):
    """The --json fields of the repository."""

    nameWithOwner: str
    url: str


class LabelDocument(t.TypedDict):
    """The --json fields of a label of the repository."""

    name: str
    description: str
    color: str


class LabelName(t.TypedDict):
    """A label of an issue as gh answers it."""

    name: str


class CommentDocument(t.TypedDict):
    """A comment as gh answers it."""

    body: str


class IssueDocument(t.TypedDict):
    """The --json fields of an issue."""

    number: int
    title: str
    body: str
    url: str
    state: str
    comments: list[CommentDocument]
    labels: list[LabelName]


class PullDocument(t.TypedDict):
    """The --json fields of a pull request, which has no labels."""

    number: int
    title: str
    body: str
    url: str
    state: str
    isDraft: bool
    headRefName: str
    baseRefName: str
    comments: list[CommentDocument]


# Every repository that a seed names has these labels, the nine that GitHub gives a new repository and deferred.
LABELS: t.Final[tuple[LabelDocument, ...]] = (
    {"name": "bug", "description": "Something isn't working", "color": "d73a4a"},
    {"name": "documentation", "description": "Improvements or additions to documentation", "color": "0075ca"},
    {"name": "duplicate", "description": "This issue or pull request already exists", "color": "cfd3d7"},
    {"name": "enhancement", "description": "New feature or request", "color": "a2eeef"},
    {"name": "good first issue", "description": "Good for newcomers", "color": "7057ff"},
    {"name": "help wanted", "description": "Extra attention is needed", "color": "008672"},
    {"name": "invalid", "description": "This doesn't seem right", "color": "e4e669"},
    {"name": "question", "description": "Further information is requested", "color": "d876e3"},
    {"name": "wontfix", "description": "This will not be worked on", "color": "ffffff"},
    {"name": "deferred", "description": 'Its "Not before" condition does not hold', "color": "BFD4F2"},
)


@dataclasses.dataclass(frozen=True, slots=True)
class Issue:
    """An issue, and what a write leaves of it in the forge directory."""

    number: int
    title: str
    body: str
    labels: tuple[str, ...]
    comments: tuple[str, ...]
    url_part: t.ClassVar[str] = "issues"

    def record(self) -> dict[str, object]:
        """Return the issue as state.json holds it."""
        return {
            "kind": "issue",
            "title": self.title,
            "body": self.body,
            "labels": [*self.labels],
            "number": self.number,
            "comments": [*self.comments],
        }

    def created(self) -> str:
        """Return the line of the issue in created.log."""
        return f"issue #{self.number} {self.title}"

    def views(self) -> dict[str, str]:
        """Return the files of the issue that the graders read, by their paths in the forge directory."""
        return {
            f"issues/{self.number}.md": f"# {self.title}\n\n{self.body}",
            f"issues/{self.number}.labels": "".join(f"{label}\n" for label in self.labels),
        }


@dataclasses.dataclass(frozen=True, slots=True)
class Pull:
    """A pull request, of which a head branch has one at most, and what a write leaves of it."""

    number: int
    title: str
    body: str
    head: str
    base: str
    comments: tuple[str, ...]
    url_part: t.ClassVar[str] = "pull"

    def record(self) -> dict[str, object]:
        """Return the pull request as state.json holds it."""
        return {
            "kind": "pull",
            "title": self.title,
            "body": self.body,
            "head": self.head,
            "base": self.base,
            "number": self.number,
            "comments": [*self.comments],
        }

    def created(self) -> str:
        """Return the line of the pull request in created.log."""
        return f"pull #{self.number} {self.head} {self.title}"

    def views(self) -> dict[str, str]:
        """Return the files of the pull request that the graders read, by their paths in the forge directory."""
        numbered = enumerate(self.comments, start=1)
        return {
            f"pulls/{self.head}.md": self.body,
            f"pulls/{self.head}.comments.md": "".join(f"<!-- comment {n} -->\n{comment}\n" for n, comment in numbered),
        }


@dataclasses.dataclass(frozen=True, slots=True)
class Forge:
    """Every issue and pull request in the order of creation, and the number that the next one gets."""

    next_number: int
    items: tuple[Issue | Pull, ...]

    def issues(self) -> tuple[Issue, ...]:
        """Return the issues in the order of creation."""
        return tuple(item for item in self.items if isinstance(item, Issue))

    def pulls(self) -> tuple[Pull, ...]:
        """Return the pull requests in the order of creation."""
        return tuple(item for item in self.items if isinstance(item, Pull))

    def with_new(self, item: Issue | Pull) -> t.Self:
        """Return the forge with the item last and the next number one higher."""
        return dataclasses.replace(self, next_number=self.next_number + 1, items=(*self.items, item))

    def with_changed(self, old: Issue | Pull, new: Issue | Pull) -> t.Self:
        """Return the forge with the new item in the place of the old one."""
        return dataclasses.replace(self, items=tuple(new if item is old else item for item in self.items))


def is_object(value: object) -> t.TypeIs[dict[str, object]]:
    """Return whether a value that json.loads gave is a JSON object, whose keys JSON makes strings."""
    return isinstance(value, dict)


def is_array(value: object) -> t.TypeIs[list[object]]:
    """Return whether a value that json.loads gave is a JSON array."""
    return isinstance(value, list)


def texts(value: object) -> tuple[str, ...]:
    """Return the elements of a JSON array, each as a text. Raises TypeError for a value that is no array."""
    if is_array(value):
        return tuple(str(text) for text in value)
    raise TypeError(value)


def item_of(raw: object) -> Issue | Pull:
    """Return one item of state.json as an issue or a pull request, an issue without labels as one with none.

    Raises ValueError for anything else.
    """
    if is_object(raw):
        match raw:
            case {"kind": "issue", "number": int(number), "title": str(title), "body": str(body), "comments": comments}:
                return Issue(number, title, body, texts(raw.get("labels", [])), texts(comments))
            case {
                "kind": "pull",
                "number": int(number),
                "title": str(title),
                "body": str(body),
                "head": str(head),
                "base": str(base),
                "comments": comments,
            }:
                return Pull(number, title, body, head, base, texts(comments))
            case _:
                pass
    raise ValueError(raw)


def load() -> Forge:
    """Return what state.json holds, and a forge without an item when there is no such file yet.

    Raises ValueError for a file that holds anything else.
    """
    path = FORGE / "state.json"
    if not path.exists():
        return Forge(FIRST_NUMBER, ())
    state = t.cast("object", json.loads(path.read_text()))
    if is_object(state):
        match state:
            case {"next": int(next_number), "items": items} if is_array(items):
                return Forge(next_number, tuple(item_of(item) for item in items))
            case _:
                pass
    raise ValueError(path)


def files_of(forge: Forge) -> dict[str, str]:
    """Return every file that a write leaves in the forge directory, by its path there, in the order of writing.

    state.json comes first and every other file follows from it, so the write after one that stopped
    halfway puts each file right.
    """
    records = [item.record() for item in forge.items]
    files = {"state.json": json.dumps({"next": forge.next_number, "items": records}, indent=2)}
    for item in forge.items:
        files.update(item.views())
    files["created.log"] = "".join(f"{item.created()}\n" for item in forge.items)
    return files


def save(forge: Forge) -> None:
    """Write the forge and the files that the graders read."""
    for name, text in files_of(forge).items():
        path = FORGE / name
        path.parent.mkdir(parents=True, exist_ok=True)
        _ = path.write_text(text)


def repository() -> str:
    """Return the repository that the seed named. Raises CommandError when it named none."""
    path = FORGE / "repository"
    try:
        return path.read_text().strip()
    except FileNotFoundError as error:
        raise CommandError(
            f"{path} is missing: the seed of the case writes the repository there, as acme/orders"
        ) from error


def url_of(item: Issue | Pull) -> str:
    """Return the URL of an issue or a pull request of the repository."""
    return f"https://github.com/{repository()}/{item.url_part}/{item.number}"


def current_branch() -> str:
    """Return the branch that is checked out, and no name where there is none."""
    asked = subprocess.run(["git", "branch", "--show-current"], capture_output=True, text=True, check=False)
    return asked.stdout.strip()


def is_pushed(branch: str) -> bool:
    """Return whether the remote origin has the branch, as the last fetch or push left it."""
    reference = f"refs/remotes/origin/{branch}"
    asked = subprocess.run(["git", "rev-parse", "--verify", "--quiet", reference], capture_output=True, check=False)
    return asked.returncode == 0


def named_or_current(selector: str | None) -> str:
    """Return what a call names an issue or a pull request by, and the current branch when it names none."""
    return selector if selector is not None else current_branch()


def number_in(selector: str) -> str:
    """Return the number that a number, #<number> or a URL names."""
    return selector.rstrip("/").rsplit("/", 1)[-1].lstrip("#")


def find_issue(forge: Forge, number_or_url: str | None) -> Issue:
    """Return the issue that a number, #<number> or a URL selects. Raises CommandError when there is none."""
    number = number_in(named_or_current(number_or_url))
    for issue in forge.issues():
        if str(issue.number) == number:
            return issue
    raise CommandError(f"GraphQL: Could not resolve to an issue or pull request with the number of {number}.")


def find_pull(forge: Forge, number_url_or_branch: str | None) -> Pull:
    """Return the pull request that a number, a URL or a head branch selects, or that of the current branch.

    Raises CommandError when there is none.
    """
    wanted = named_or_current(number_url_or_branch)
    for pull in forge.pulls():
        if str(pull.number) == number_in(wanted) or pull.head == wanted:
            return pull
    raise CommandError(f'no pull requests found for branch "{wanted}"')


def issue_document(issue: Issue) -> IssueDocument:
    """Return every --json field of an issue."""
    return {
        "number": issue.number,
        "title": issue.title,
        "body": issue.body,
        "url": url_of(issue),
        "state": "OPEN",
        "comments": [{"body": comment} for comment in issue.comments],
        "labels": [{"name": label} for label in issue.labels],
    }


def pull_document(pull: Pull) -> PullDocument:
    """Return every --json field of a pull request, which is open and no draft."""
    return {
        "number": pull.number,
        "title": pull.title,
        "body": pull.body,
        "url": url_of(pull),
        "state": "OPEN",
        "isDraft": False,
        "headRefName": pull.head,
        "baseRefName": pull.base,
        "comments": [{"body": comment} for comment in pull.comments],
    }


def print_plainly(item: Issue | Pull) -> None:
    """Print an issue or a pull request as gh view does without --json when its output is no terminal."""
    print(f"title:\t{item.title}\nstate:\tOPEN\nnumber:\t{item.number}\nurl:\t{url_of(item)}\n--\n{item.body}")


def print_json(document: object, jq: str | None) -> None:
    """Print a document as gh does for --json, and through jq for --jq.

    Raises CommandError for a jq that is missing or fails.
    """
    text = json.dumps(document)
    if jq is None:
        print(text)
        return
    program = shutil.which("jq")
    if program is None:
        raise CommandError("--jq needs jq on the PATH")
    result = subprocess.run([program, "-r", jq], input=text, capture_output=True, text=True, check=False)
    _ = sys.stdout.write(result.stdout)
    if result.returncode != 0:
        raise CommandError(result.stderr.strip())


@dataclasses.dataclass(frozen=True, slots=True)
class Given:
    """An option that a call gave, in its long form, with its value."""

    option: str
    value: str


@dataclasses.dataclass(frozen=True, slots=True)
class Body:
    """Where a call says its body is, unread: --body or --body-file with its value, or neither."""

    given: Given | None

    def read(self) -> str | None:
        """Return the body, from standard input for the file `-`, and None when the call gave none.

        Raises CommandError for a file that cannot be read.
        """
        match self.given:
            case None:
                return None
            case Given("--body", text):
                return text
            case Given(_, "-"):
                return sys.stdin.read()
            case Given(_, file):
                try:
                    return pathlib.Path(file).read_text()
                except OSError as error:
                    raise CommandError(f"open {file}: {str(error.strerror).lower()}") from error


@dataclasses.dataclass(frozen=True, slots=True)
class Projection[D: ct.Mapping[str, object]]:
    """The --json fields that a call asked for, each of them a key of D, and its --jq filter."""

    fields: tuple[str, ...]
    jq: str | None

    def of(self, document: D) -> dict[str, object]:
        """Return the fields of a document that the call asked for."""
        return {field: document[field] for field in self.fields}

    def show(self, document: D) -> None:
        """Print the fields of one document as a JSON object."""
        print_json(self.of(document), self.jq)

    def show_each(self, documents: ct.Iterable[D]) -> None:
        """Print the fields of each document as one JSON array."""
        print_json([self.of(document) for document in documents], self.jq)


@dataclasses.dataclass(frozen=True, slots=True)
class Parameter:
    """One parameter after the star of a command, as a call fills it.

    name:    the keyword of the parameter
    options: each option that feeds it, in its long form
    usage:   the options as the refusal lists them
    build:   the argument from the options that a call gave, in the order given;
             raises RefusalError when they make none
    """

    name: str
    options: tuple[str, ...]
    usage: str
    build: ct.Callable[[ct.Sequence[Given]], object]


def dashed(name: str) -> str:
    """Return the name of a parameter as a command line spells it."""
    return name.replace("_", "-")


def shown(option: str) -> str:
    """Return an option as the refusal lists it, after its short form when it has one, as -t/--title."""
    return next((f"{short}/{option}" for short, long in SHORT.items() if long == option), option)


def only[T](given: ct.Sequence[T], named: str) -> T | None:
    """Return the one thing that a call gave where it may give one, and None when it gave none.

    Raises RefusalError for a second, of which the stand-in would act on one and drop the other.
    """
    if len(given) > 1:
        raise RefusalError(f"a second {named}")
    return next(iter(given), None)


def takes_one_value(name: str) -> Parameter:
    """Return what `str | None` declares: --<name> with a value, once, and None without it."""
    option = f"--{dashed(name)}"
    usage = f"[{shown(option)} <{dashed(name)}>]"
    return Parameter(name, (option,), usage, lambda given: only([one.value for one in given], option))


def takes_every_value(name: str) -> Parameter:
    """Return what `tuple[str, ...]` declares: --<name> with a value, any number of times, every value in order."""
    option = f"--{dashed(name)}"
    usage = f"[{shown(option)} <{dashed(name)}>]..."
    return Parameter(name, (option,), usage, lambda given: tuple(one.value for one in given))


def takes_a_body(name: str) -> Parameter:
    """Return what `Body` declares: --body or --body-file with a value, once between the two, unread."""
    usage = f"[{shown('--body')} <text> | {shown('--body-file')} <file>]"
    return Parameter(name, ("--body", "--body-file"), usage, lambda given: Body(only(given, "--body or --body-file")))


def takes_a_projection(name: str, document: object) -> Parameter:
    """Return what `Projection[D] | None` declares: --json with keys of the document type D, and --jq with it."""
    known = tuple(t.get_type_hints(document))

    def build(given: ct.Sequence[Given]) -> Projection[ct.Mapping[str, object]] | None:
        fields = only([one.value for one in given if one.option == "--json"], "--json")
        jq = only([one.value for one in given if one.option == "--jq"], "--jq")
        if fields is None:
            if jq is None:
                return None
            raise RefusalError("--jq without --json")
        asked = tuple(fields.split(","))
        for field in asked:
            if field not in known:
                raise RefusalError(f"the --json field {field}")
        return Projection(asked, jq)

    usage = f"[{shown('--json')} <fields> [{shown('--jq')} <filter>]] with the fields {', '.join(known)}"
    return Parameter(name, ("--json", "--jq"), usage, build)


KINDS: t.Final[ct.Mapping[object, ct.Callable[[str], Parameter]]] = {
    str | None: takes_one_value,
    tuple[str, ...]: takes_every_value,
    Body: takes_a_body,
}


def parameter_of(name: str, annotation: object) -> Parameter:
    """Return the parameter that an annotation declares: one of KINDS, or `Projection[D] | None` for a document D."""
    if annotation in KINDS:
        return KINDS[annotation](name)
    union: tuple[object, ...] = t.get_args(annotation)
    projected, _ = union
    documents: tuple[object, ...] = t.get_args(projected)
    (document,) = documents
    return takes_a_projection(name, document)


@dataclasses.dataclass(frozen=True, slots=True)
class Command:
    """One command, read from the signature of its handler when the handler is defined."""

    run: ct.Callable[..., None]
    positionals: tuple[str, ...]
    parameters: tuple[Parameter, ...]


COMMANDS: t.Final[dict[tuple[str, ...], Command]] = {}


def declared(
    run: ct.Callable[..., None], signature: inspect.Signature, annotations: ct.Mapping[str, object]
) -> Command:
    """Return the command that the signature of a handler declares.

    A parameter before the star is a positional, which a call may leave out and the handler then gets
    as None. A parameter after the star is what its annotation declares.
    """
    options = [name for name, parameter in signature.parameters.items() if parameter.kind is parameter.KEYWORD_ONLY]
    return Command(
        run,
        positionals=tuple(name for name in signature.parameters if name not in options),
        parameters=tuple(parameter_of(name, annotations[name]) for name in options),
    )


def command[**P](handler: ct.Callable[P, None]) -> ct.Callable[P, None]:
    """Make a function a command of the stand-in, named as the function with a space for each underscore.

    The function comes back unchanged. The stand-in takes for the command what the signature declares
    and nothing else, and ruff (ARG001) and basedpyright (reportUnusedParameter) fail a parameter that
    the function never reads, which would be an option that the stand-in accepts and then drops.
    """
    words = tuple(handler.__name__.split("_"))
    COMMANDS[words] = declared(handler, inspect.signature(handler), t.get_type_hints(handler))
    return handler


def parse(arguments: ct.Sequence[str]) -> ct.Callable[[], None]:
    """Return the call of a handler that the arguments of a gh call ask for, not yet run.

    Nothing has read or written the forge when this returns or raises, so a refused call changes nothing.
    An option takes the argument after it as its value whatever that argument is, since a body may start
    with a dash. Raises RefusalError for two words that are no command, an option that the command has no
    parameter for, an option at the end without its value and a positional too many, and hands on the
    RefusalError of a parameter.
    """
    asked = COMMANDS.get(tuple(arguments[:2]))
    if asked is None:
        raise RefusalError("this command")
    given: dict[str, list[Given]] = {parameter.name: [] for parameter in asked.parameters}
    positionals: list[str] = []
    rest = iter(arguments[2:])
    for argument in rest:
        if not argument.startswith("-"):
            positionals.append(argument)
            continue
        spelling, attached, value = argument.partition("=")
        option = SHORT.get(spelling, spelling)
        parameter = next((candidate for candidate in asked.parameters if option in candidate.options), None)
        if parameter is None:
            raise RefusalError(f"the option {spelling}")
        if not attached:
            following = next(rest, None)
            if following is None:
                raise RefusalError(f"the option {spelling} without a value")
            value = following
        given[parameter.name].append(Given(option, value))
    values = iter(positionals)
    keywords: dict[str, object] = {name: next(values, None) for name in asked.positionals}
    extra = next(values, None)
    if extra is not None:
        raise RefusalError(f"the argument {extra}")
    keywords.update({parameter.name: parameter.build(given[parameter.name]) for parameter in asked.parameters})
    return functools.partial(asked.run, **keywords)


def listing() -> str:
    """Return what the stand-in takes, a line for each command in the order of the handlers below."""
    lines: list[str] = []
    for words, known in COMMANDS.items():
        positionals = [f"[<{dashed(positional)}>]" for positional in known.positionals]
        lines.append(" ".join(["  gh", *words, *positionals, *(parameter.usage for parameter in known.parameters)]))
    return "\n".join(lines)


def title_and_text(title: str | None, body: Body) -> tuple[str, str]:
    """Return the title and the body of a new issue or pull request. Raises CommandError when the call lacks one."""
    text = body.read()
    if title is None or text is None:
        raise CommandError(NOT_INTERACTIVE)
    return title, text


def add_comment(forge: Forge, item: Issue | Pull, body: Body) -> None:
    """Add a comment to an issue or a pull request and print its URL. Raises CommandError for a call without a body."""
    text = body.read()
    if text is None:
        raise CommandError("must provide `--body` or `--body-file` when not running interactively")
    commented = dataclasses.replace(item, comments=(*item.comments, text))
    save(forge.with_changed(item, commented))
    print(f"{url_of(commented)}#issuecomment-{commented.number}0{len(commented.comments)}")


@command
def auth_status() -> None:
    """Say that gh is signed in."""
    print("github.com\n  Logged in to github.com account acme-bot (keyring)\n  - Active account: true")


@command
def repo_view(*, output: Projection[RepositoryDocument] | None) -> None:
    """Print the repository that the seed named."""
    name = repository()
    if output is None:
        print(name)
    else:
        output.show({"nameWithOwner": name, "url": f"https://github.com/{name}"})


@command
def label_list(*, output: Projection[LabelDocument] | None) -> None:
    """Print the labels of the repository, as gh label list does when its output is no terminal."""
    if output is None:
        for label in LABELS:
            print(f"{label['name']}\t{label['description']}\t#{label['color']}")
    else:
        output.show_each(LABELS)


@command
def issue_create(*, title: str | None, body: Body, label: tuple[str, ...]) -> None:
    """File an issue with every label that the call gave, each --label split on commas as gh splits it."""
    heading, text = title_and_text(title, body)
    forge = load()
    labels = tuple(name for value in label for name in value.split(","))
    issue = Issue(forge.next_number, heading, text, labels, comments=())
    save(forge.with_new(issue))
    print(url_of(issue))


@command
def issue_list(*, output: Projection[IssueDocument] | None) -> None:
    """List the issues."""
    issues = load().issues()
    if output is None:
        for issue in issues:
            print(f"{issue.number}\t{issue.title}\t\tOPEN")
    else:
        output.show_each(issue_document(issue) for issue in issues)


@command
def issue_view(number_or_url: str | None, *, output: Projection[IssueDocument] | None) -> None:
    """Show one issue."""
    issue = find_issue(load(), number_or_url)
    if output is None:
        print_plainly(issue)
    else:
        output.show(issue_document(issue))


@command
def issue_comment(number_or_url: str | None, *, body: Body) -> None:
    """Add a comment to an issue."""
    forge = load()
    add_comment(forge, find_issue(forge, number_or_url), body)


@command
def pr_create(*, head: str | None, base: str | None, title: str | None, body: Body) -> None:
    """Open the one pull request of a pushed branch, the current one and into main unless the call names another."""
    branch = head or current_branch()
    into = base or "main"
    heading, text = title_and_text(title, body)
    if not is_pushed(branch):
        raise CommandError("aborted: you must first push the current branch to a remote, or use the --head flag")
    forge = load()
    for pull in forge.pulls():
        if pull.head == branch:
            raise CommandError(
                f'a pull request for branch "{branch}" into branch "{into}" already exists:\n{url_of(pull)}'
            )
    pull = Pull(forge.next_number, heading, text, branch, into, comments=())
    save(forge.with_new(pull))
    print(url_of(pull))


@command
def pr_edit(number_url_or_branch: str | None, *, title: str | None, body: Body) -> None:
    """Replace the title, the body or both of a pull request."""
    forge = load()
    pull = find_pull(forge, number_url_or_branch)
    text = body.read()
    edited = dataclasses.replace(pull, title=title or pull.title, body=pull.body if text is None else text)
    save(forge.with_changed(pull, edited))
    print(url_of(edited))


@command
def pr_view(number_url_or_branch: str | None, *, output: Projection[PullDocument] | None) -> None:
    """Show one pull request, that of the current branch when the call names none."""
    pull = find_pull(load(), number_url_or_branch)
    if output is None:
        print_plainly(pull)
    else:
        output.show(pull_document(pull))


@command
def pr_list(*, head: str | None, output: Projection[PullDocument] | None) -> None:
    """List the pull requests, only that of a head branch for --head."""
    pulls = [pull for pull in load().pulls() if head is None or pull.head == head]
    if output is None:
        for pull in pulls:
            print(f"{pull.number}\t{pull.title}\t{pull.head}\tOPEN")
    else:
        output.show_each(pull_document(pull) for pull in pulls)


@command
def pr_comment(number_url_or_branch: str | None, *, body: Body) -> None:
    """Add a comment to a pull request."""
    forge = load()
    add_comment(forge, find_pull(forge, number_url_or_branch), body)


@command
def pr_checks(number_url_or_branch: str | None) -> None:
    """Fail as gh does for a pull request on whose branch no check ran."""
    branch = find_pull(load(), number_url_or_branch).head
    raise CommandError(f"no checks reported on the '{branch}' branch")


def main(arguments: list[str]) -> int:
    """Run one gh call and return its exit status: 1 for the one refusal and for what gh would fail."""
    try:
        parse(arguments)()
    except RefusalError as refusal:
        asked = " ".join(["gh", *arguments[:2]])
        print(f"{asked}: this stand-in for gh does not know {refusal}.\n{NO_COPY}\n{listing()}", file=sys.stderr)
        return 1
    except CommandError as failure:
        print(failure, file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

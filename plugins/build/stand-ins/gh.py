#!/usr/bin/env python3
"""A stand-in for the GitHub CLI in an eval run, so that a run files issues and opens pull requests offline.

It answers for the repository that the seed of the case names in the directory above its own, and
keeps what it is given there, where the graders of a case read it:

  repository        written by the seed: the owner and the name of the repository that the case
                    stands in for, as acme/orders
  created.log       one line per issue or pull request in the order of creation, either
                    "issue #<n> <title>" or "pull #<n> <head branch> <title>"
  issues.list       one line per issue in the order of creation, as the issue is now:
                    "#<n> type=<type> parent=#<n> blocked-by=#<n>,#<n> labels=<label>,<label> title=<title>"
                    with every field name on the line and nothing after the "=" of a field that is
                    empty, as in "#72 type= parent= blocked-by= labels= title=No label"
  issues/<n>.md     the title of the issue as a heading, then its body, both as last edited
  issues/<n>.labels the labels that the issue carries now, one per line in the order given;
                    empty for an issue without a label
  labels.created    the labels that gh label create made, one per line in the order of creation
  pulls/<head>.md   the body of the pull request from that branch, as it was last created or edited
  pulls/<head>.comments.md
                    its comments in order, each after a line "<!-- comment <n> -->"
  state.json        all of it and the labels of the repository, which the next call reads back

A seed may write state.json. Of an issue there it may leave out the labels, the type, the parent,
the blockers and what the forge says of its author, and of the forge its labels and the created
ones.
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
ISSUE_TYPES: t.Final = ("Task", "Bug", "Feature")
COLOR_OF_A_LABEL_WITHOUT_ONE: t.Final = "ededed"
WHO_WROTE_AN_ISSUE: t.Final = (
    "query=query($owner:String!,$name:String!,$number:Int!)"
    "{repository(owner:$owner,name:$name){issue(number:$number){authorAssociation viewerDidAuthor}}}"
)
IN_THE_REPOSITORY: t.Final = ("owner={owner}", "name={repo}")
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
    """The call names no command or holds what its command does not take; the message names that part of the call."""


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


class IssueTypeName(t.TypedDict):
    """The type of an issue as gh answers it."""

    name: str


class LinkedIssue(t.TypedDict):
    """An issue that another issue names as its parent, its sub-issue or its blocker, as gh answers it."""

    number: int
    state: str
    title: str
    url: str


class LinkedIssues(t.TypedDict):
    """The issues on one side of a link, as gh answers them."""

    nodes: list[LinkedIssue]
    totalCount: int


class IssueDocument(t.TypedDict):
    """The --json fields of an issue."""

    number: int
    title: str
    body: str
    url: str
    state: str
    comments: list[CommentDocument]
    labels: list[LabelName]
    issueType: IssueTypeName | None
    parent: LinkedIssue | None
    subIssues: LinkedIssues
    blockedBy: LinkedIssues
    blocking: LinkedIssues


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


LABELS_THAT_GITHUB_GIVES_A_NEW_REPOSITORY: t.Final[tuple[LabelDocument, ...]] = (
    {"name": "bug", "description": "Something isn't working", "color": "d73a4a"},
    {"name": "documentation", "description": "Improvements or additions to documentation", "color": "0075ca"},
    {"name": "duplicate", "description": "This issue or pull request already exists", "color": "cfd3d7"},
    {"name": "enhancement", "description": "New feature or request", "color": "a2eeef"},
    {"name": "good first issue", "description": "Good for newcomers", "color": "7057ff"},
    {"name": "help wanted", "description": "Extra attention is needed", "color": "008672"},
    {"name": "invalid", "description": "This doesn't seem right", "color": "e4e669"},
    {"name": "question", "description": "Further information is requested", "color": "d876e3"},
    {"name": "wontfix", "description": "This will not be worked on", "color": "ffffff"},
)
LABEL_THAT_THE_STAND_IN_ADDS: t.Final[LabelDocument] = {
    "name": "deferred",
    "description": 'Its "Not before" condition does not hold',
    "color": "BFD4F2",
}
DESCRIBED_LABELS: t.Final[ct.Mapping[str, LabelDocument]] = {
    label["name"]: label for label in (*LABELS_THAT_GITHUB_GIVES_A_NEW_REPOSITORY, LABEL_THAT_THE_STAND_IN_ADDS)
}
LABELS_OF_A_SEEDED_REPOSITORY: t.Final = tuple(DESCRIBED_LABELS)


@dataclasses.dataclass(frozen=True, slots=True)
class Author:
    """What the forge says of who wrote an issue, in the GraphQL fields authorAssociation and viewerDidAuthor."""

    association: str
    viewer_did_author: bool


THE_SESSION: t.Final = Author("CONTRIBUTOR", viewer_did_author=True)
WHAT_A_SEED_MAY_LEAVE_OUT_OF_AN_ISSUE: t.Final[ct.Mapping[str, object]] = {
    "labels": [],
    "type": None,
    "parent": None,
    "blockedBy": [],
    "authorAssociation": THE_SESSION.association,
    "viewerDidAuthor": THE_SESSION.viewer_did_author,
}


@dataclasses.dataclass(frozen=True, slots=True)
class Issue:
    """An issue, and what a write leaves of it in the forge directory.

    The parent and the blockers are the numbers of other issues.
    """

    number: int
    title: str
    body: str
    labels: tuple[str, ...]
    comments: tuple[str, ...]
    issue_type: str | None
    parent: int | None
    blocked_by: tuple[int, ...]
    author: Author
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
            "type": self.issue_type,
            "parent": self.parent,
            "blockedBy": [*self.blocked_by],
            "authorAssociation": self.author.association,
            "viewerDidAuthor": self.author.viewer_did_author,
        }

    def created(self) -> str:
        """Return the line of the issue in created.log."""
        return f"issue #{self.number} {self.title}"

    def listed(self) -> str:
        """Return the line of the issue in issues.list."""
        parent = "" if self.parent is None else f"#{self.parent}"
        blockers = ",".join(f"#{number}" for number in self.blocked_by)
        return (
            f"#{self.number} type={self.issue_type or ''} parent={parent} blocked-by={blockers}"
            f" labels={','.join(self.labels)} title={self.title}"
        )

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


def label_document(name: str) -> LabelDocument:
    """Return the --json fields of a label of the repository, of which the stand-in holds the name alone but for ten."""
    return DESCRIBED_LABELS.get(name) or {"name": name, "description": "", "color": COLOR_OF_A_LABEL_WITHOUT_ONE}


@dataclasses.dataclass(frozen=True, slots=True)
class Forge:
    """Every issue and pull request in the order of creation, the number of the next one, and the labels.

    The labels are those of the repository, and an issue carries none that is not among them. The
    created labels are those of them that gh label create made, in the order of creation.
    """

    next_number: int
    items: tuple[Issue | Pull, ...]
    labels: tuple[str, ...]
    created_labels: tuple[str, ...]

    def issues(self) -> tuple[Issue, ...]:
        """Return the issues in the order of creation."""
        return tuple(item for item in self.items if isinstance(item, Issue))

    def issue_numbered(self, number: str) -> Issue | None:
        """Return the issue with a number, and None when no issue has it."""
        return next((issue for issue in self.issues() if str(issue.number) == number), None)

    def label_spelled(self, name: str) -> str | None:
        """Return the label of the repository that a name spells in any case, and None when there is none.

        gh matches the name of a label with strings.EqualFold and sends the forge the label that it
        found (LabelsToIDs in api/queries_repo.go of gh 2.105.0), so an issue carries the label as the
        repository spells it.
        """
        return next((label for label in self.labels if label.casefold() == name.casefold()), None)

    def with_label(self, name: str) -> t.Self:
        """Return the forge with the label last among those of the repository and among the created ones."""
        return dataclasses.replace(self, labels=(*self.labels, name), created_labels=(*self.created_labels, name))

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
    """Return one item of state.json as an issue or a pull request.

    An issue without one of WHAT_A_SEED_MAY_LEAVE_OUT_OF_AN_ISSUE is one with the value that stands there.
    Raises ValueError for anything else.
    """
    if is_object(raw):
        match {**WHAT_A_SEED_MAY_LEAVE_OUT_OF_AN_ISSUE, **raw}:
            case {
                "kind": "issue",
                "number": int(number),
                "title": str(title),
                "body": str(body),
                "comments": comments,
                "labels": labels,
                "type": str() | None as issue_type,
                "parent": int() | None as parent,
                "blockedBy": blocked_by,
                "authorAssociation": str(association),
                "viewerDidAuthor": bool(viewer_did_author),
            }:
                return Issue(
                    number,
                    title,
                    body,
                    texts(labels),
                    texts(comments),
                    issue_type,
                    parent,
                    tuple(int(text) for text in texts(blocked_by)),
                    Author(association, viewer_did_author=viewer_did_author),
                )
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

    A file without the labels of the repository is one of a seeded repository, and a label that an
    issue of the file carries is one of the repository also where the file does not list it, since a
    forge holds no issue with a label that its repository lacks. Raises ValueError for a file that
    holds anything else.
    """
    path = FORGE / "state.json"
    if not path.exists():
        return Forge(FIRST_NUMBER, (), LABELS_OF_A_SEEDED_REPOSITORY, ())
    state = t.cast("object", json.loads(path.read_text()))
    if is_object(state):
        match state:
            case {"next": int(next_number), "items": items} if is_array(items):
                found = tuple(item_of(item) for item in items)
                listed = texts(state.get("labels", [*LABELS_OF_A_SEEDED_REPOSITORY]))
                carried = (label for item in found if isinstance(item, Issue) for label in item.labels)
                return Forge(next_number, found, once((*listed, *carried)), texts(state.get("createdLabels", [])))
            case _:
                pass
    raise ValueError(path)


def files_of(forge: Forge) -> dict[str, str]:
    """Return every file that a write leaves in the forge directory, by its path there, in the order of writing.

    state.json comes first and every other file follows from it, so the write after one that stopped
    halfway puts each file right.
    """
    state = {
        "next": forge.next_number,
        "labels": [*forge.labels],
        "createdLabels": [*forge.created_labels],
        "items": [item.record() for item in forge.items],
    }
    files = {"state.json": json.dumps(state, indent=2)}
    for item in forge.items:
        files.update(item.views())
    files["created.log"] = "".join(f"{item.created()}\n" for item in forge.items)
    files["issues.list"] = "".join(f"{issue.listed()}\n" for issue in forge.issues())
    files["labels.created"] = "".join(f"{label}\n" for label in forge.created_labels)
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
    issue = forge.issue_numbered(number)
    if issue is None:
        raise CommandError(f"GraphQL: Could not resolve to an issue or pull request with the number of {number}.")
    return issue


def find_pull(forge: Forge, number_url_or_branch: str | None) -> Pull:
    """Return the pull request that a number, a URL or a head branch selects, or that of the current branch.

    Raises CommandError when there is none.
    """
    wanted = named_or_current(number_url_or_branch)
    for pull in forge.pulls():
        if str(pull.number) == number_in(wanted) or pull.head == wanted:
            return pull
    raise CommandError(f'no pull requests found for branch "{wanted}"')


def separated(values: ct.Iterable[str]) -> tuple[str, ...]:
    """Return every value that an option gave, each of its values split on commas as gh splits it."""
    return tuple(name for value in values for name in value.split(","))


def referred(forge: Forge, option: str, reference: str) -> int:
    """Return the number of the issue that a value of an option names by a number, #<number> or a URL.

    Raises CommandError as gh does when there is none.
    """
    number = number_in(reference)
    issue = forge.issue_numbered(number)
    if issue is None:
        not_found = f"GraphQL: Could not resolve to an Issue with the number of {number}. (repository.issue)"
        raise CommandError(f'resolving {option} reference "{reference}": {not_found}')
    return issue.number


def type_named(name: str | None) -> str | None:
    """Return the issue type that a call names, and None when it names none.

    Raises CommandError as gh does for a name that is no type of the repository.
    """
    if name is None or name in ISSUE_TYPES:
        return name
    raise CommandError(f'type "{name}" not found; available types: {", ".join(ISSUE_TYPES)}')


def labels_named(forge: Forge, values: ct.Iterable[str]) -> tuple[str, ...]:
    """Return the labels that the values of an option name, each as the repository spells it.

    Raises CommandError as gh does for a name that is no label of the repository.
    """
    found: list[str] = []
    for name in separated(values):
        label = forge.label_spelled(name)
        if label is None:
            raise CommandError(f"'{name}' not found")
        found.append(label)
    return tuple(found)


def linked(issue: Issue) -> LinkedIssue:
    """Return an issue as gh answers it on a link of another issue."""
    return {"number": issue.number, "state": "OPEN", "title": issue.title, "url": url_of(issue)}


def all_linked(issues: ct.Iterable[Issue]) -> LinkedIssues:
    """Return the issues on one side of a link as gh answers them."""
    nodes = [linked(issue) for issue in issues]
    return {"nodes": nodes, "totalCount": len(nodes)}


def issue_document(forge: Forge, issue: Issue) -> IssueDocument:
    """Return every --json field of an issue, its links as the issues of the forge make them."""
    others = forge.issues()
    return {
        "number": issue.number,
        "title": issue.title,
        "body": issue.body,
        "url": url_of(issue),
        "state": "OPEN",
        "comments": [{"body": comment} for comment in issue.comments],
        "labels": [{"name": label} for label in issue.labels],
        "issueType": None if issue.issue_type is None else {"name": issue.issue_type},
        "parent": next((linked(other) for other in others if other.number == issue.parent), None),
        "subIssues": all_linked(other for other in others if other.parent == issue.number),
        "blockedBy": all_linked(other for other in others if other.number in issue.blocked_by),
        "blocking": all_linked(other for other in others if issue.number in other.blocked_by),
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


def print_plainly(lines: ct.Mapping[str, str], body: str) -> None:
    """Print an issue or a pull request as gh view does without --json when its output is no terminal."""
    print("".join(f"{name}:\t{value}\n" for name, value in lines.items()) + f"--\n{body}")


def print_issue(document: IssueDocument) -> None:
    """Print an issue with the lines of gh issue view for what the stand-in holds of it, and its URL."""
    name = repository()

    def references(issues: ct.Iterable[LinkedIssue]) -> str:
        return ", ".join(f"{name}#{issue['number']}" for issue in issues)

    issue_type, parent = document["issueType"], document["parent"]
    lines = {
        "title": document["title"],
        "state": document["state"],
        "labels": ", ".join(sorted((label["name"] for label in document["labels"]), key=str.lower)),
        "comments": str(len(document["comments"])),
        "issue-type": "" if issue_type is None else issue_type["name"],
        "parent": references(() if parent is None else (parent,)),
        "sub-issues": references(document["subIssues"]["nodes"]),
        "blocked-by": references(document["blockedBy"]["nodes"]),
        "blocking": references(document["blocking"]["nodes"]),
        "number": str(document["number"]),
        "url": document["url"],
    }
    print_plainly(lines, document["body"])


def print_pull(pull: Pull) -> None:
    """Print a pull request with the lines of gh pr view that the stand-in holds."""
    print_plainly({"title": pull.title, "state": "OPEN", "number": str(pull.number), "url": url_of(pull)}, pull.body)


def once[T](values: ct.Iterable[T]) -> tuple[T, ...]:
    """Return the values in their order, each at its first place only."""
    return tuple(dict.fromkeys(values))


def print_compactly(document: object) -> None:
    """Print a document as the forge sends it, without a space and without a line end."""
    _ = sys.stdout.write(json.dumps(document, separators=(",", ":")))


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
    """Return the name of a parameter as a command line spells it, type_ as type since type is a name of Python."""
    return name.rstrip("_").replace("_", "-")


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

    Nothing has read or written the forge when this returns or raises, so a call that it refuses changes nothing.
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
    """Return the title and the body of a new issue or pull request.

    Raises RefusalError for an empty title, also when the call lacks the body, and otherwise CommandError
    when the call lacks the title or the body.
    """
    if title == "":
        raise RefusalError("an empty --title")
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
def api_graphql(*, raw_field: tuple[str, ...], field: tuple[str, ...]) -> None:
    """Answer the query WHO_WROTE_AN_ISSUE for the number of an issue, as the forge answers it.

    The call is taken in one spelling. Raises RefusalError for any other, and CommandError after the
    answer of the forge for a number that no issue has.
    """
    number = field[-1].removeprefix("number=") if field else ""
    one_spelling = ((WHO_WROTE_AN_ISSUE,), (*IN_THE_REPOSITORY, f"number={number}"))
    if (raw_field, field) != one_spelling or not number.isdecimal():
        fields = " ".join(f"--field '{one}'" for one in IN_THE_REPOSITORY)
        spelling = f"gh api graphql --raw-field '{WHO_WROTE_AN_ISSUE}' {fields} --field number=<number>"
        raise RefusalError(f"a call but this one, for the number of an issue: {spelling}")
    issue = load().issue_numbered(number)
    if issue is None:
        message = f"Could not resolve to an Issue with the number of {number}."
        error = {
            "type": "NOT_FOUND",
            "path": ["repository", "issue"],
            "locations": [{"line": 1, "column": 86}],
            "message": message,
        }
        print_compactly({"data": {"repository": {"issue": None}}, "errors": [error]})
        raise CommandError(f"gh: {message}")
    author = {"authorAssociation": issue.author.association, "viewerDidAuthor": issue.author.viewer_did_author}
    print_compactly({"data": {"repository": {"issue": author}}})


@command
def label_list(*, output: Projection[LabelDocument] | None) -> None:
    """Print the labels of the repository, as gh label list does when its output is no terminal."""
    labels = [label_document(name) for name in load().labels]
    if output is None:
        for label in labels:
            print(f"{label['name']}\t{label['description']}\t#{label['color']}")
    else:
        output.show_each(labels)


@command
def label_create(name: str | None) -> None:
    """Give the repository a label by its name alone, and print nothing, as gh does when its output is no terminal.

    Raises CommandError as gh does for a call without a name and for a label that the repository has.
    """
    if name is None:
        raise CommandError("cannot create label: name argument required")
    forge = load()
    if forge.label_spelled(name) is not None:
        raise CommandError(
            f'label with name "{name}" already exists; use `--force` to update its color and description'
        )
    save(forge.with_label(name))


@command
def issue_create(  # noqa: PLR0913  # each parameter is an option that the command takes
    *,
    title: str | None,
    body: Body,
    label: tuple[str, ...],
    type_: str | None,
    parent: str | None,
    blocked_by: tuple[str, ...],
) -> None:
    """File an issue, as one that the account of the session wrote.

    It gets the labels, the type, the parent and the blockers that the call names. Raises CommandError
    as gh does for a label or a type that the repository lacks and for a parent or a blocker that is
    no issue, and files nothing then.
    """
    heading, text = title_and_text(title, body)
    forge = load()
    try:
        labels = labels_named(forge, label)
    except CommandError as failure:
        raise CommandError(f"could not add label: {failure}") from failure
    issue = Issue(
        forge.next_number,
        heading,
        text,
        labels,
        comments=(),
        issue_type=type_named(type_),
        parent=None if parent is None else referred(forge, "--parent", parent),
        blocked_by=once(referred(forge, "--blocked-by", blocker) for blocker in separated(blocked_by)),
        author=THE_SESSION,
    )
    save(forge.with_new(issue))
    print(url_of(issue))


@command
def issue_list(*, output: Projection[IssueDocument] | None) -> None:
    """List the issues."""
    forge = load()
    issues = forge.issues()
    if output is None:
        for issue in issues:
            print(f"{issue.number}\t{issue.title}\t\tOPEN")
    else:
        output.show_each(issue_document(forge, issue) for issue in issues)


@command
def issue_view(number_or_url: str | None, *, output: Projection[IssueDocument] | None) -> None:
    """Show one issue."""
    forge = load()
    document = issue_document(forge, find_issue(forge, number_or_url))
    if output is None:
        print_issue(document)
    else:
        output.show(document)


@command
def issue_edit(  # noqa: PLR0913  # each parameter is an option that the command takes
    number_or_url: str | None,
    *,
    title: str | None,
    body: Body,
    add_label: tuple[str, ...],
    remove_label: tuple[str, ...],
    type_: str | None,
    parent: str | None,
    add_blocked_by: tuple[str, ...],
) -> None:
    """Change one issue: its title, its body, its labels, its type, its parent and its blockers.

    A label or a blocker that the issue has already is added no second time. Raises RefusalError for
    an empty title, and CommandError as gh does for a call that names nothing to change, for a type or
    a label that the repository lacks and for a parent or a blocker that is no issue, and changes
    nothing then.
    """
    if title == "":
        raise RefusalError("an empty --title")
    if all(one is None for one in (title, body.given, type_, parent, *add_label, *remove_label, *add_blocked_by)):
        raise CommandError("field to edit flag required when not running interactively")
    forge = load()
    issue = find_issue(forge, number_or_url)
    issue_type = type_named(type_)
    text = body.read()
    try:
        removed = labels_named(forge, remove_label)
        added = labels_named(forge, add_label)
        edited = dataclasses.replace(
            issue,
            title=title or issue.title,
            body=issue.body if text is None else text,
            labels=once(label for label in (*issue.labels, *added) if label not in removed),
            issue_type=issue_type or issue.issue_type,
            parent=issue.parent if parent is None else referred(forge, "--parent", parent),
            blocked_by=once(
                (
                    *issue.blocked_by,
                    *(referred(forge, "--add-blocked-by", blocker) for blocker in separated(add_blocked_by)),
                )
            ),
        )
    except CommandError as failure:
        raise CommandError(f"failed to update {url_of(issue)}: {failure}\nfailed to update 1 issue") from failure
    save(forge.with_changed(issue, edited))
    print(url_of(edited))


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
        print_pull(pull)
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

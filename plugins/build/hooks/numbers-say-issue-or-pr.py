#!/usr/bin/env python3
"""Stop hook: each number of an issue or a pull request in a message to the operator says which of the two it is.

At the end of a turn of the lead it sends the last message back while its prose holds a `#` number that neither
`issue`, `PR` nor `pull request` stands right before, such as a bare `#456`, the second number of `issues #5 and #6`
or `owner/repository#456`. Code, fenced or inline, and the address of a link are left out, since they are not prose.
It runs at Stop alone, so the report of a subagent, which only an agent reads, owes the words nothing.

It sends a message back as often as the message fails, since the word before a number is always open to the agent,
and Claude Code ends the turn after 8 blocks in a row (CLAUDE_CODE_STOP_HOOK_BLOCK_CAP).
"""

import json
import re
import sys
import typing as t

import reply_prose

NUMBER = re.compile(r"(?<!&)#\d+(?!\w)")
SAYS_WHICH = re.compile(r"\b(?:[Ii]ssue|[Pp]ull request|PR)\s\[?$")
LINK_TARGET = re.compile(r"\]\([^)]*\)")
ADDRESS = re.compile(r"https?://\S+")


def json_object(value: object, name: str) -> dict[str, object]:
    """Return the value as a JSON object, whose keys are strings. Exits 1, naming it, when it is no object."""
    if not isinstance(value, dict):
        sys.exit(f"numbers-say-issue-or-pr.py: {name} is no JSON object")
    return t.cast("dict[str, object]", value)


def bare_numbers(prose: str) -> list[str]:
    """Return the `#` numbers of a line's prose that no word saying issue or pull request stands right before."""
    text = ADDRESS.sub("", LINK_TARGET.sub("]", prose))
    return [found.group() for found in NUMBER.finditer(text) if not SAYS_WHICH.search(text, 0, found.start())]


def answer(hook_input: dict[str, object]) -> dict[str, object] | None:
    """Return the hook's output at the end of a turn of the lead, or None to let the turn end."""
    message = str(hook_input.get("last_assistant_message", ""))
    found = [(line, numbers) for line, prose in reply_prose.lines(message) if (numbers := bare_numbers(prose))]
    if not found:
        return None
    numbers = ", ".join(dict.fromkeys(number for _, of_line in found for number in of_line))
    quoted = "\n".join(f"> {line}" for line, _ in found)
    reason = (
        f"The message holds a number that does not say whether it is an issue or a pull request ({numbers}), "
        f"in these lines:\n{quoted}\n"
        "Write the whole message again with the word right before each such number, as in issue #456 and PR #567, "
        "and with a word for every number, as in issue #555 and issue #556. "
        "A number of another repository names that repository too, as in issue #77 on `acme/orders`. "
        "Put a quote that must keep its form in code font, write a number that is neither in words, "
        "and change nothing else. The principle `name-things` holds the rule."
    )
    return {"decision": "block", "reason": reason}


def main() -> None:
    """Read the hook input on stdin and print the output, if any."""
    output = answer(json_object(t.cast("object", json.load(sys.stdin)), "the hook input"))
    if output is not None:
        json.dump(output, sys.stdout)


if __name__ == "__main__":
    main()

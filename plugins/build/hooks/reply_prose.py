# ruff: noqa: INP001  # a module beside the hook scripts that import it, which no package holds
"""The prose of a reply: its lines outside fenced code, each without its inline code."""

import collections.abc as ct
import re

INLINE_CODE = re.compile(r"(`+).*?(?<!`)\1(?!`)")
FENCE = re.compile(r"\s*(`{3,}|~{3,})")


def lines(reply: str) -> ct.Iterator[tuple[str, str]]:
    """Yield each line of the reply outside fenced code, stripped, with its prose: the line without inline code."""
    opening = ""
    for line in reply.splitlines():
        fence = FENCE.match(line)
        if fence and not opening:
            opening = fence.group(1)
        elif fence and fence.group(1)[0] == opening[0] and len(fence.group(1)) >= len(opening):
            opening = ""
        elif not opening:
            yield line.strip(), INLINE_CODE.sub("", line)

# A fix put a grader into the page bullet on the opposite kind and patched its neighbour

- **Date**: 2026-12-29
- **Caught in**: [feat(build): take the design file out of the skills, the hook and the rules](https://github.com/lyngon/devkit/pull/412)

The fix round that added `does-not-end-on-main` for issue 393 described it in the bullet of `docs/conventions/evals.md` on a file whose name the run chooses, which is graded on its path and not on its words, though the grader reads the words of one file at a fixed path.
To keep an older sentence of that bullet true, the round added "that reads a path" to it, which read two ways, one of them false.
A reviewer of the round named it, and the sentences now stand in the bullet on a commit of the agent, with the older sentence as it was.

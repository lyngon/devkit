# A page kept a sentence that its new section contradicts

- **Date**: 2026-12-08
- **Caught in**: [feat(evals): hold every grader to what its run left](https://github.com/lyngon/devkit/pull/317)

The change for issue 308 gave `docs/conventions/evals.md` a section which says that a `tool_used` grader with `max: 0` alone fails every run.
A bullet further down, which the change left as it was, still said that such a grader on `Edit` and `Write` passes a run.
The reviewer of pull request 317 found the two lines, and the bullet now names `min: 0` too.

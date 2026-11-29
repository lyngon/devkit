# A docstring stated its rule in words that did not parse

- **Date**: 2026-11-29
- **Caught in**: [fix(build): read unprotected-roots only as a key of the frontmatter's mapping](https://github.com/lyngon/devkit/pull/282)

In the docstring of `require_mapping` in `plugins/build/skills/live-mutation/scripts/unprotected_roots.py`, the agent wrote "Every line at the start of one is a key" for a line at the left margin.
`build:comment-auditor` flagged the phrase as unclear, and the agent rewrote it in the words of the skill's reference `the-tool.md`.
A second audit then deleted the rule from the docstring, since the code and the tests state it.

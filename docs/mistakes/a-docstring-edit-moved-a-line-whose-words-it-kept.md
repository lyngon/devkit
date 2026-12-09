# A docstring edit moved a line whose words it kept

- **Date**: 2026-12-09
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

The delegate that named the hook as a reader in the docstrings of `devenv/agent-identity.py` took one space out of the `token` row of the usage block, so that the row's text started one column left of the other rows.
No word of the row had changed, and no check reads the alignment of a docstring.
The lead and both reviewers saw it in the diff, and the space is back.

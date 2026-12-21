# A lead compared an eval case whose prompt had the base write the outcome unasked

- **Date**: 2026-12-21
- **Caught in**: [fix(repo): write a first test and a docstring for a Python project](https://github.com/lyngon/devkit/pull/371)

For issue 350 the lead had the prompt of `init-activates-the-python-environment` neither ask for a first test nor forbid one, and started a comparison of 6 runs and one more start of 3 runs on that wording.
With the skill text before the fix, 3 of 3 runs wrote a test and a docstring unasked, so the case scored 1.00 with and without the fix, and 2.63 USD went to a wording that is no longer in the tree.
The lead's own row on the design of the case had named that risk, and one start at the base commit would have shown it before the comparison.

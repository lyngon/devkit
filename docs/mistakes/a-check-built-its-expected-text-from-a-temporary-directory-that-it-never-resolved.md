# A check built its expected text from a temporary directory that it never resolved

- **Date**: 2026-12-12
- **Caught in**: [fix(repo): escape every control character in the hook's context](https://github.com/lyngon/devkit/pull/344)

Two new checks in `plugins/repo/hooks/tests/hooks.sh` built the text that they expect from `$tmp`, which the test takes from `mktemp -d` as it is, where the hook reports the physical path of the tree.
Every older check builds its text from `$project`, which `new_project` resolves, so only the two new checks failed when `TMPDIR` was a symbolic link to a directory.
The review of pull request 344 showed it in two runs, and the one check that replaces the two takes the path from the worktree that it made.

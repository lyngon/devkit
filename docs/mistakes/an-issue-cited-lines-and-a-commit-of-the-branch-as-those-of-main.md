# An issue cited lines and a commit of the branch as those of main

- **Date**: 2026-12-09
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

While it worked on issue 323, the lead filed issue 343 with line numbers "on main" that it had read in the worktree of its branch, where a longer docstring moved the lines by two, and it cited a commit of the unpushed branch in a comment on issue 336.
A reader of either text could not find what it pointed at.
The two reviews of the work trail read both against main, and the texts now cite main at a commit that is on it.

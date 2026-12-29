# A new grader had no check on the state that an arena leaves

- **Date**: 2026-12-29
- **Caught in**: [feat(build): take the design file out of the skills, the hook and the rules](https://github.com/lyngon/devkit/pull/412)

The checks of `does-not-end-on-main`, the grader of the two gate cases on the branch that a run ends on, ran it on a seeded working directory without a worktree, though the test of the same cases builds what `build:arena` leaves, the worktree of a candidate on a branch of its own.
A run that stays on `main` beside such a worktree breaks the rule of the grader, and no check held the grader to it.
A reviewer of the round named it, and the test now fails the grader on that state and passes it on a new branch beside the worktree.

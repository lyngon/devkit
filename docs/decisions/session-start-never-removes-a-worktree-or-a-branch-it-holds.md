# Session start never removes a worktree or a branch it holds

Session start leaves every worktree on disk, also the worktree of a crashed session in which git sees nothing to keep, because its ignored files, such as `tmp/` and `.terraform/`, may hold the only copy of a handover, a work trace or a proposal.
It deletes a local branch whose changes are already in the default branch, but never a branch that a worktree holds: one that git refuses to delete because of the worktree, such as the branch checked out in it or the branch it is rebasing.
A worktree does not hold `worktree-<name>`, the branch that Claude Code creates with `.claude/worktrees/<name>`, once another branch is checked out there, so session start deletes that branch as it deletes any other.

## Considered options

- A guard that keeps `worktree-<name>` while `.claude/worktrees/<name>` exists, in case Claude Code needs the branch to leave the worktree or to enter it again.
  Claude Code 2.1.332 needed the branch for neither, in 80 runs with the branch and without it.

Enforced by: test-repo-hooks for the branches that session start deletes and keeps, and judgment

# Session start never removes a worktree or a branch it holds

Worktrees of crashed sessions, and worktrees the operator chose to keep, stay on disk until a person removes them, even when git sees nothing in them to keep.
Their ignored files, such as `tmp/` and `.terraform/`, may hold the only copy of a handover, a work trace or a proposal.
Claude Code already runs a worktree's life.
It locks the worktree of a live session and offers to remove it at an interactive exit.

Session start may delete local branches whose changes are already in the default branch, but never one that a worktree holds.
A worktree holds the branches that git refuses to delete because of it, such as the branch checked out in it and the branch it is rebasing.
It does not hold `worktree-<name>`, the branch that Claude Code creates with `.claude/worktrees/<name>`, once another branch is checked out there, so session start deletes that branch as it deletes any other.

## Considered options

- A guard that keeps `worktree-<name>` while `.claude/worktrees/<name>` exists, in case Claude Code needs the branch to leave the worktree or to enter it again.
  On Claude Code 2.1.332 it needed the branch for neither.
  `ExitWorktree` returned the same tool result with the branch as without it, in one run each, for `keep`, for `remove` and for `remove` with one commit on the branch checked out there.
  That result names the branch whether or not the branch exists, and in both runs of a removal without the branch, Claude Code logged that it could not delete the branch and the removal succeeded.
  A second session started with `--worktree <name>` entered the existing worktree and did not create the branch again, in one run with the branch and in one without.
  The Keep or Remove dialog of an interactive exit was not measured.

Enforced by: test-repo-hooks for the branches that session start deletes and keeps, and judgment

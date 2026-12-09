# Session start never removes a worktree or a branch it holds

Session start leaves every worktree on disk, also the worktree of a crashed session in which git sees nothing to keep, because its ignored files, such as `tmp/` and `.terraform/`, may hold the only copy of a handover, a work trace or a proposal.
It may delete a local branch whose changes are already in the default branch of origin, but never one that a worktree holds: a branch that git refuses to delete because of the worktree, such as the branch checked out in it or the branch it is rebasing.
A worktree does not hold `worktree-<name>`, the branch that Claude Code creates with `.claude/worktrees/<name>`, once another branch is checked out there, so session start deletes that branch as it deletes any other.

## Considered options

- A guard that keeps `worktree-<name>` while `.claude/worktrees/<name>` exists, in case Claude Code needs the branch to leave the worktree or to enter it again.
  On Claude Code 2.1.332 a session left the worktree the same way without the branch as with it in each of 39 pairs of runs, and a second session entered it without the branch in 1 run.

Enforced by: test-repo-hooks for the branches that session start deletes and keeps, and judgment

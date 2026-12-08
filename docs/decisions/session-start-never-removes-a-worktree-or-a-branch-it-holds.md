# Session start never removes a worktree or a branch it holds

Worktrees of crashed sessions, and worktrees the operator chose to keep, stay on disk until a person removes them, even when git sees nothing in them to keep.
Their ignored files, such as `tmp/` and `.terraform/`, may hold the only copy of a handover, a work trace or a proposal.
Claude Code already runs a worktree's life.
It locks the worktree of a live session and removes it or offers to remove it at an interactive exit.

Session start may delete local branches whose changes are already in the default branch, but never one that a worktree holds.
A worktree holds the branches that git refuses to delete because of it, such as the branch checked out in it and the branch it is rebasing.
It does not hold `worktree-<name>`, the branch that Claude Code creates with `.claude/worktrees/<name>`, once another branch is checked out there, so session start deletes that branch as it deletes any other.

## Considered options

- A guard that keeps `worktree-<name>` while `.claude/worktrees/<name>` exists, in case Claude Code needs the branch to leave the worktree or to enter it again.
  On Claude Code 2.1.332 it needed the branch for neither.
  - At `/exit`, an interactive session whose worktree was on another branch, with no uncommitted file, showed the same dialog, where one came, and the same closing line with `worktree-<name>` as without it, in 16 runs each, and no screen of those runs named `worktree-<name>`.
    In 14 of each 16 runs, Claude Code showed the Keep or Remove dialog, which named the branch that the worktree was on, with Keep chosen in 7 runs and Remove in 7.
    In the other 2 runs, of a session without `--name` on a branch with no commit of its own, Claude Code removed the worktree without asking.
  - When the worktree on another branch held an untracked, a modified or a staged file, Claude Code showed the dialog in 23 of 23 runs of a session without `--name`, 16 of them on a branch with no commit of its own.
    The dialog said how many files were uncommitted and that removing the worktree would lose them, and after Remove the files were gone, in 14 of 14 runs.
    The screen after `/exit` and the screen after the answer were the same with `worktree-<name>` as without it, in each of 10 pairs of those runs.
  - When an ignored file was the only uncommitted content, Claude Code removed the worktree without asking, and the file was gone, in 6 of 6 runs of a session without `--name` on a branch with no commit of its own.
    `worktree-<name>` existed in 4 of those runs, in 2 of them as the branch that the worktree was still on, and was gone in the other 2, so keeping the branch does not keep the file.
  - `ExitWorktree` returned the same tool result, which names `worktree-<name>` even when the branch is gone, in one run each with the branch and without it, for `keep`, for `remove` and for `remove` with one commit on the branch checked out there.
  - At each removal without the branch, 2 through `ExitWorktree` and 18 at `/exit`, Claude Code wrote to its debug log that it could not delete the branch, and the removal succeeded.
  - A second session started with `--worktree <name>` entered the existing worktree and did not create the branch again, in one run with the branch and in one without.
  - No run covered a session that held conversation turns.

Enforced by: test-repo-hooks for the branches that session start deletes and keeps, and judgment

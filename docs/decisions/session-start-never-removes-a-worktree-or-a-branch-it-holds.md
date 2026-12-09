# Session start never removes a worktree or a branch it holds

Session start leaves worktrees of crashed sessions, and worktrees the operator chose to keep, on disk, even when git sees nothing in them to keep.
Their ignored files, such as `tmp/` and `.terraform/`, may hold the only copy of a handover, a work trace or a proposal.
Claude Code already runs a worktree's life.
It locks the worktree of a live session, and at an interactive exit it removes the worktree without asking when the session has no `--name` and git sees nothing in the worktree to keep, or offers to remove it.
On Claude Code 2.1.332, in 84 runs of `/exit` in the session that created the worktree with `--worktree`, it removed the worktree without asking in each of the 24 that had no `--name`, a clean `git status` and a branch with no commit of its own, and it asked in each of the other 60.
An ignored file was in 13 of those 24 worktrees and was gone afterwards.
One conversation turn before `/exit`, in 9 of the 24 runs and in 4 of the 60, did not change whether Claude Code asked.
In each of 4 more runs, 1 of them with a turn, a second session without `--name` that started with `--worktree <name>` entered the worktree of a killed session, in which git saw nothing to keep, and at `/exit` removed it without asking, with the ignored file in it.
No run covered an ignored file that the session itself wrote with a tool, more than one turn, a session that loads installed plugins and their hooks, or `/exit` in a worktree that the session entered with `EnterWorktree`.

Session start may delete local branches whose changes are already in the default branch, but never one that a worktree holds.
A worktree holds the branches that git refuses to delete because of it, such as the branch checked out in it and the branch it is rebasing.
It does not hold `worktree-<name>`, the branch that Claude Code creates with `.claude/worktrees/<name>`, once another branch is checked out there, so session start deletes that branch as it deletes any other.

## Considered options

- A guard that keeps `worktree-<name>` while `.claude/worktrees/<name>` exists, in case Claude Code needs the branch to leave the worktree or to enter it again.
  On Claude Code 2.1.332 it needed the branch for neither.
  - At `/exit`, an interactive session whose worktree was on another branch, with a clean `git status`, showed the same dialog, where one came, and the same closing line with `worktree-<name>` as without it, in 20 runs each without a conversation turn and in 6 runs each with one turn.
    Each dialog named the branch that the worktree was on.
  - When that worktree held an untracked, a modified or a staged file, the dialog came, and the screen after `/exit` and the screen after the answer were the same with `worktree-<name>` as without it, in each of 10 pairs of runs of a session without `--name`.
  - `ExitWorktree` returned the same tool result, which names `worktree-<name>` even when the branch is gone, in one run each with the branch and without it, for `keep`, for `remove` and for `remove` with one commit on the branch checked out there.
  - At each removal without the branch, 2 through `ExitWorktree` and 25 at `/exit`, Claude Code wrote to its debug log that it could not delete the branch, and the removal succeeded.
  - A second session started with `--worktree <name>` entered the existing worktree and did not create the branch again, in one run with the branch and in one without.

Enforced by: test-repo-hooks for the branches that session start deletes and keeps, and judgment

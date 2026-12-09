# Session start never removes a worktree or a branch it holds

Worktrees of crashed sessions, and worktrees the operator chose to keep, stay on disk until a person removes them, even when git sees nothing in them to keep.
Their ignored files, such as `tmp/` and `.terraform/`, may hold the only copy of a handover, a work trace or a proposal.
Claude Code already runs a worktree's life.
It locks the worktree of a live session, and at an interactive exit it removes the worktree without asking when the session has no `--name` and git sees nothing in the worktree to keep, or offers to remove it.
On Claude Code 2.1.332, in 67 runs of `/exit` in a session without a conversation turn, it removed the worktree without asking in each of the 11 that had no `--name`, a clean `git status` and a branch with no commit of its own.
An ignored file was in 6 of those 11 worktrees and was gone afterwards.
In each of the other 56 runs, Claude Code asked.
In 13 more runs of a session without `--name`, one conversation turn before `/exit` did not change whether Claude Code asked.
It removed the worktree without asking in each of the 9 that had a clean `git status` and a branch with no commit of its own, 5 of them with an ignored file that was gone afterwards, and it asked in each of the 4 that had one commit on the branch.
In each of 4 more runs, 1 of them with a turn, a second session without `--name` that started with `--worktree <name>` entered the worktree of a killed session, in which git saw nothing to keep, and at `/exit` removed it without asking, with the ignored file in it.
No run covered an ignored file that the session itself wrote with a tool, more than one turn, or a turn in a session that loads plugins and hooks.

Session start may delete local branches whose changes are already in the default branch, but never one that a worktree holds.
A worktree holds the branches that git refuses to delete because of it, such as the branch checked out in it and the branch it is rebasing.
It does not hold `worktree-<name>`, the branch that Claude Code creates with `.claude/worktrees/<name>`, once another branch is checked out there, so session start deletes that branch as it deletes any other.

## Considered options

- A guard that keeps `worktree-<name>` while `.claude/worktrees/<name>` exists, in case Claude Code needs the branch to leave the worktree or to enter it again.
  On Claude Code 2.1.332 it needed the branch for neither.
  - At `/exit`, an interactive session whose worktree was on another branch, with no uncommitted file, showed the same dialog, where one came, and the same closing line with `worktree-<name>` as without it, in 16 runs each.
    Each dialog named the branch that the worktree was on.
  - When that worktree held an untracked, a modified or a staged file, the dialog came, and the screen after `/exit` and the screen after the answer were the same with `worktree-<name>` as without it, in each of 10 pairs of runs of a session without `--name`.
  - `ExitWorktree` returned the same tool result, which names `worktree-<name>` even when the branch is gone, in one run each with the branch and without it, for `keep`, for `remove` and for `remove` with one commit on the branch checked out there.
  - At each removal without the branch, 2 through `ExitWorktree` and 18 at `/exit`, Claude Code wrote to its debug log that it could not delete the branch, and the removal succeeded.
  - A second session started with `--worktree <name>` entered the existing worktree and did not create the branch again, in one run with the branch and in one without.
  - With one conversation turn before `/exit`, a session without `--name` whose worktree was on another branch showed the same dialog or none, and the same text after `/exit` or after the answer, with `worktree-<name>` as without it, in each of 6 pairs of runs.
    Both runs of each pair left the worktree, or both removed it.

Enforced by: test-repo-hooks for the branches that session start deletes and keeps, and judgment

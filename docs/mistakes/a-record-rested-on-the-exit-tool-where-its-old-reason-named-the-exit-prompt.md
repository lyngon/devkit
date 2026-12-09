# A record rested on the exit tool where its old reason named the exit prompt

- **Date**: 2026-12-08
- **Caught in**: [fix(repo): settle the five small defects that the decision review met](https://github.com/lyngon/devkit/pull/325)

The decision record on what session start removes had kept `worktree-<name>` because Claude Code's exit prompt works from that branch.
To say that Claude Code does not need the branch, the lead had `ExitWorktree` run in headless sessions, and the record listed the prompt of an interactive exit as not measured.
The review of the work trace pointed at the gap, and interactive sessions then showed the same dialog at `/exit` with the branch as without it in 14 of 16 runs each, and no dialog either way in the other 2.

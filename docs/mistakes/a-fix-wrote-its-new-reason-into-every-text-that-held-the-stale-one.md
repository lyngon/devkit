# A fix wrote its new reason into every text that held the stale one

- **Date**: 2026-12-08
- **Caught in**: [fix(repo): settle the five small defects that the decision review met](https://github.com/lyngon/devkit/pull/325)

One reason, pinned to a version of Claude Code, had gone stale in three texts at once: the README, the reference of `repo:init` and a comment in `scripts/validate-marketplace.sh`.
The lead's brief asked for the measured reason in each of the three, and the delegate moved the third copy from the comment into the failure message of the check.
The review of the work trace named it as the same drift waiting to recur, and the message is the one from before again, so that the file it names holds the reason.

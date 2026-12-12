# A lead called a state constructed without running the line that leaves it

- **Date**: 2026-12-12
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

Two reviewers showed that the hook's line for an inherited App is false about `gh` when `GH_TOKEN` is unset, and the lead of the change for issue 323 left the state unbuilt, on the reason that no program in the tree leaves it.
The token line of `agent-identity` is a command substitution, and it leaves `GH_TOKEN` set and empty when its command cannot start, which nobody had run.
The review of pull request 346 ran it, and the hook now has a line for an App's git identity without a token.

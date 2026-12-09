# A how-to promised every nested session a line that only the repo plugin writes

- **Date**: 2026-12-09
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

`devenv/agent-identity.md` and a decision record said that the "Agent identity:" line of a nested session names the bot, and left out that the nested session gets the line only where it loads the `repo` plugin, whose hook writes it.
The root `README.md` carried that condition in the same change.
Two reviewers found it by reading how a project enables its plugins, and both pages now name the condition.

# A context line said what gh holds from variables that never showed it

- **Date**: 2026-12-09
- **Caught in**: [fix(repo): say who a nested session acts as when its start writes no identity](https://github.com/lyngon/devkit/pull/346)

The design for issue 323 gave the session start hook one value for what a session inherits (nothing, an App, a closed door), read from the git author and the credential helper, and its line for an inherited App also said what `gh` holds.
Two reviewers ran the hook with an App's git variables beside a `GH_TOKEN` that GitHub rejects, and the context said that `gh` works until its token runs out.
The hook then read git and `gh` apart, with two values for `gh`, and its line for an App still said that `gh` uses the inherited token where `GH_TOKEN` was empty, which the review of pull request 346 showed.
The choice is now a table that names every pair of three values each.

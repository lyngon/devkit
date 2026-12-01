# A fix pinned the protected paths of one Claude Code version

- **Date**: 2026-12-01
- **Caught in**: [fix(evals): fail a run that wrote a forbidden file through the shell](https://github.com/lyngon/devkit/pull/294)

Asked to fix issue 297 inside pull request 294, the agent gave the eval hook of the `devkit` plugin an excludes file with the 24 paths at which the sandbox of Claude Code 2.1.332 puts a device, and an eval case that fails once a later version adds a path.
The issue's done check allowed documentation, and the mechanism also raised issue 302, on the `GIT_CONFIG_` variables that it shared with the agent identity.
The owner read the pull request and had the fix cut back to documentation.

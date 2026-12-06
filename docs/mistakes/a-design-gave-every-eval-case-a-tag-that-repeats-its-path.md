# A design gave every eval case a tag that repeats its path

- **Date**: 2026-12-02
- **Caught in**: [feat(evals): hold every grader to what its run left](https://github.com/lyngon/devkit/pull/317)

To run the eval cases of one plugin, the design for issue 301 put the name of the plugin as a tag into each of the 70 cases, with a check to hold the tag to the directory.
The agent had measured that a name pattern cannot select a plugin and that a tag can, and had not looked for a way that reads the path, though the help it had printed lists `--eval-dir`.
The owner asked whether the harness could be pointed at one plugin, and two tries showed that it takes the directory of a plugin's cases as its eval directory, so no case changes.

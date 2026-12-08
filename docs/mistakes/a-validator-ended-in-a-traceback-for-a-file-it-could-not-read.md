# A validator ended in a traceback for a file it could not read

- **Date**: 2026-12-08
- **Caught in**: [feat(evals): hold every grader to what its run left](https://github.com/lyngon/devkit/pull/317)

`read_grader` in `scripts/validate-graders.py` caught `UnicodeDecodeError` and `yaml.YAMLError` and nothing else.
A grader that is a link to a missing file, a directory named like a grader, and a frontmatter value that PyYAML reads as an impossible date each ended the check in a traceback, with no line that names the path and the rule.
The reviewer of pull request 317 reproduced all three, and each now fails its path with a remedy.

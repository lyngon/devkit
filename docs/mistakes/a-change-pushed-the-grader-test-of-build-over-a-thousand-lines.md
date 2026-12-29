# A change pushed the grader test of build over a thousand lines

- **Date**: 2026-12-29
- **Caught in**: [feat(build): take the design file out of the skills, the hook and the rules](https://github.com/lyngon/devkit/pull/412)

The checks that the change for issue 393 added for two gate cases and one new case took `plugins/build/tests/eval-graders.sh` from 892 to 1,044 lines, and the lead read the diff of the test without counting the file.
The file had stood at 1,408 lines two days earlier, which `a-brief-put-the-checks-of-one-plugins-cases-into-the-test-of-another-plugin.md` records for checks of another plugin.
Two reviewers of the branch counted it, and nine checks that another check already holds are gone, while the checks of the `live-mutation-*` cases run in a test of their own, which leaves the file at 740 lines.

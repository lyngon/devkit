# A test copied a table of closing keywords with the check that passes a closed parent

- **Date**: 2026-12-29
- **Caught in**: [feat(build): take the design file out of the skills, the hook and the rules](https://github.com/lyngon/devkit/pull/412)

For the grader of `add-skill-finishes-a-planned-change` on the issue that its pull request closes, a delegate of the change for issue 393 copied the keyword table of the test of `discover` into a test of `devkit`, with the check that `Closes #71, closes #72.` passes, and spelled one character class of the pattern another way.
Issue 71 of both seeds is the parent design, which the owner closes, and two spellings let no check hold the copies equal.
Two reviewers of the branch named it, and the test of `devkit` now holds its grader equal to the grader of `discover` but for the repository, so the table stands in one test, whose check names an issue outside the design.

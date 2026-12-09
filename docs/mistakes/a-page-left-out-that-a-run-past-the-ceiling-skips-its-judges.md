# A page left out that a run past the ceiling skips its judges

- **Date**: 2026-12-08
- **Caught in**: [feat(evals): give compare-evals a one-commit start and a cost ceiling](https://github.com/lyngon/devkit/pull/326)

The change for issue 309 wrote into `docs/conventions/evals.md` that the harness ends no run that is on when it reaches its cost ceiling, and said nothing more about that run.
The help of the harness, which the lead had printed before the design, says that such a run skips its paid graders while its free graders still score it, so its score may lack the vote of a judge.
The reviewer of pull request 326 quoted the help, and the page now says what one measured run showed: the result lists the skipped judge as a grader that failed.

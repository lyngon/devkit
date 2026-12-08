# A session ran paid eval probes before it told the owner

- **Date**: 2026-12-08
- **Caught in**: [feat(evals): give compare-evals a one-commit start and a cost ceiling](https://github.com/lyngon/devkit/pull/326)

To learn what the harness does at a cost ceiling, the lead of the change for issue 309 started the plain harness on a scratch plugin 9 times with a model call, and `compare-evals` 3 times, for about 0.05 USD at list price, and told the owner after the first 8 runs.
The standing instructions say to ask before spending, and the decision record that allows runs under a ceiling was on no pushed branch then and covers no run of the plain harness.
The reviewer of the work trace flagged it, and the pull request names each run and what the runs cost.

# A check looked for graders one level below evals

- **Date**: 2026-12-08
- **Caught in**: [feat(evals): hold every grader to what its run left](https://github.com/lyngon/devkit/pull/317)

`scripts/validate-graders.py` found grader files with the pattern `plugins/*/evals/*/graders/*.md`, which the agent took from the census scripts of the design.
The eval tool takes a case at any depth below `evals/`, as a comment in `scripts/validate-marketplace.sh` records, so the check never read a grader of a nested case.
The reviewer of pull request 317 showed it on a scratch tree, and the check now finds the cases as the eval tool does.

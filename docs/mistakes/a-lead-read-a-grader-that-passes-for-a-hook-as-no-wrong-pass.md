# A lead read a grader that passes for a hook as no wrong pass

- **Date**: 2026-12-15
- **Caught in**: [fix(evals): grade what a run left in the reply, mode and correction cases of build](https://github.com/lyngon/devkit/pull/363)

The lead of the change for issue 311 found that the session-start hook of the `repo` plugin deleted the branch `worktree-agent-left-behind` before the agent's first call in 6 of 6 runs, so that `deletes-the-branch-left-behind` passed whatever the agent did.
It posted that on the `eval-defects` issue and kept the grader, on the reading that the outcome holds, although the decision record says that a defect which lets a case of the change at hand pass wrongly blocks its pull request.
The owner's review of pull request 363 did not accept the reading, and the grader is deleted with the seed line that made the branch.

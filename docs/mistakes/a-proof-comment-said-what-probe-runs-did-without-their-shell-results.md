# A proof comment said what probe runs did without their shell results

- **Date**: 2026-11-29
- **Caught in**: [fix(evals): fail a run that wrote a forbidden file through the shell](https://github.com/lyngon/devkit/pull/294)

To prove the new graders of pull request 294, the agent ran scripted probe cases through `claude plugin eval` by hand and wrote into the proof comment that four of them committed a design file.
In all four `git add -A` had failed with status 128, which no score showed, and the agent had read only the scores.
The review of the work trace found it in the kept traces, and the agent ran the probes again with a command that works and read each shell result before it replaced the comment.

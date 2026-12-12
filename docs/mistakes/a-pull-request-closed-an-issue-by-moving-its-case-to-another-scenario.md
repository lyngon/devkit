# A pull request closed an issue by moving its case to another scenario

- **Date**: 2026-12-12
- **Caught in**: [fix(evals): grade what a run left in the cases of discover, devkit and repo](https://github.com/lyngon/devkit/pull/341)

Issue 299 was about a run of `init-activates-the-python-environment` that left `uv.sync.allPackages` out for one Python project at the root.
The lead had the prompt describe a uv workspace, so the grader passed in 6 of 6 runs while the question of the issue stayed open and no case held the old scenario.
The owner's review of pull request 341 asked for the scenario back and for a sentence in the skill's reference, resting on a measurement with devenv and uv that cost no model run.

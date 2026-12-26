# A grader failed a correct form of the step that the draft body named

- **Date**: 2026-12-26
- **Caught in**: [fix(repo): install the devenv that devenv.lock pins in CI](https://github.com/lyngon/devkit/pull/399)

The two graders that the change for issue 395 added matched `nodes.nixpkgs.locked`, and the lead had proven the pattern on two other correct forms of the step.
The draft body listed a third form under "Not verified", a step that resolves the node through the inputs of the root, and the pattern fails that form.
The review of the work trace named the form, and the pattern now reads any locked node.

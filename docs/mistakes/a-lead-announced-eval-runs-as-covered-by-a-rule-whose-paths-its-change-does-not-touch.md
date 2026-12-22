# A lead announced eval runs as covered by a rule whose paths its change does not touch

- **Date**: 2026-12-22
- **Caught in**: [fix(evals): refuse what the stand-in gh does not act on, and let the lints read it](https://github.com/lyngon/devkit/pull/384)

The lead of the change for issues 340 and 348 told the owner twice that it would start four comparisons for about 7 USD without an answer, on the decision record that lets a session start the eval runs that its change owes.
The rule that says which change owes a run lists `plugins/**/skills/**`, `plugins/**/hooks/**` and `plugins/**/agents/**` under `paths`, and the change touched a stand-in under `plugins/build/evals/`, its test and a page.
The review of the work trace held the plan against the rule, no comparison started, and the lead asked the owner.

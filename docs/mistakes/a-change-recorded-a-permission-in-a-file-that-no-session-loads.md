# A change recorded a permission in a file that no session loads

- **Date**: 2026-12-09
- **Caught in**: [feat(evals): give compare-evals a one-commit start and a cost ceiling](https://github.com/lyngon/devkit/pull/326)

The change for issue 309 wrote into a decision record that a session starts the eval runs its change owes without asking, and linked the record from one line of `docs/conventions/evals.md`.
The standing instructions, which every session loads, still say to ask before spending money, and no rule file named the record.
The reviewer of pull request 326 searched the loaded files for the permission and found nothing, and the pull request then gave the rule `a-skill-change-owes-an-eval` a clause that carried it.

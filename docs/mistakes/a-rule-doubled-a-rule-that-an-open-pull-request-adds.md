# A rule doubled a rule that an open pull request adds

- **Date**: 2026-12-12
- **Caught in**: [fix(evals): grade what a run left in the cases of discover, devkit and repo](https://github.com/lyngon/devkit/pull/341)

For a claim to have read more than was read, which the ledger held from pull request 326, the lead of pull request 341 had a delegate write a rule and deleted the ledger file.
Pull request 346 was open with a rule of its own for the same mistake and the same deletion, and the two heads merge without a conflict, so `main` would have held two rules on one mistake.
The lead had looked at no open pull request for the ledger file, the owner's review named the double, and pull request 341 dropped its rule and put the file back.

# A stand-in required on write a field that it took as optional on read

- **Date**: 2026-12-12
- **Caught in**: [fix(evals): grade what a run left in the cases of discover, devkit and repo](https://github.com/lyngon/devkit/pull/341)

To record the labels of an issue, a delegate made the stand-in `gh` of the eval cases read `item["labels"]` when it writes its records and `item.get("labels")` when it answers a question.
A seeded issue without the field then failed a write halfway, and the delegate gave the one such seed the field by hand.
The lead named it in the work trace and left it, and the owner's review of pull request 341 had an item without labels behave everywhere as one with an empty list.

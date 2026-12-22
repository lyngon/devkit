# A lead judged skill sentences as procedure where runs at the base showed an outcome

- **Date**: 2026-12-22
- **Caught in**: [fix(build): review a work trace before the push and answer a delegate's points by number](https://github.com/lyngon/devkit/pull/380)

The lead of the change for issue 355 judged the new sentences of `build:pull-request` on a work trace to be procedure by the rule `a-skill-change-owes-an-eval`, on the ground that a pull request ends in the same state whatever the order of review and push, and planned no eval case.
The review of the work trace doubted that ground, and 3 runs of a throwaway case at `origin/main` and 3 at the new text showed that a hand-over session posts an unreviewed trail without the sentences and a reviewed one with them.
The change then got the case `pull-request-reviews-an-unreviewed-trail`, which one start at the base commit would have called for before the first brief.

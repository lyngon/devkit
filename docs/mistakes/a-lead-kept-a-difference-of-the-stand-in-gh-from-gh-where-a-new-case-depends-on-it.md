# A lead kept a difference of the stand-in gh from gh where a new case depends on it

- **Date**: 2026-12-27
- **Caught in**: [feat(discover): file the design of approach as issues](https://github.com/lyngon/devkit/pull/410)

The lead of the change for issue 392 briefed the stand-in `gh` of the eval cases to look a label up in `gh issue edit` and to leave `gh issue create` taking any label, so that no existing case would meet a new failure.
The cases of that change have a session file a sub-issue with `needs-decision`, and a run that never creates the label would have passed on the stand-in and failed on GitHub.
Two reviewers of the branch named it before the first paid run, one of them from the source of `gh`, and both commands now look a label up in the one list of the repository's labels.

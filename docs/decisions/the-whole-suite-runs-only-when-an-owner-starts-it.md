# The whole suite runs only when an owner starts it

A pull request runs the eval cases that it changes, so a grader that went stale with a release of Claude Code or of a model was found only when a session happened to run its case.
An owner starts a run of the whole suite at one commit by asking a session, and the cost ceiling given with that request is the go-ahead up to that ceiling.
No schedule, no CI job and no skill starts one, because whoever starts a run pays for it, and a calendar would spend in months when nothing changed.

## Consequences

- Between two runs of the whole suite, a stale grader in a case that no pull request changes stays unknown.

Enforced by: judgment

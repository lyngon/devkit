# A design of an approval in several forge calls said nothing of a stopped run, a second run or another writer

- **Date**: 2026-12-26
- **Caught in**: [docs(rules): add three rules for mistakes that a design session repeated](https://github.com/lyngon/devkit/pull/394)

The design for issue 246 has a session approve a design of several changes in several calls to the forge, and it said nothing of an approval that stops midway, of a second run, of a body that changes under the label `ready`, or of an edit by the session over one that the owner made in the issue.
The session had read neither `make-operations-idempotent` nor `separate-before-serializing-shared-state`, the principles that ask those questions.
The review of the design by another session named the four gaps, and the design now sets `ready` last, takes it off before a body changes and edits the body that it reads from the forge in the same turn.

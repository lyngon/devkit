# A skill sentence said "before" where one call of gh writes both at once

- **Date**: 2026-12-27
- **Caught in**: [feat(discover): file the design of approach as issues](https://github.com/lyngon/devkit/pull/410)

The text of `discover:approach` said that `ready` comes off an issue before its body changes.
By a reviewer's read of the source of `gh` 2.105.0, one `gh issue edit` that takes a label off and writes a body sends the two writes side by side, so a session could follow the sentence with one call and leave new text under `ready`.
The text now asks for a call of its own that has ended before the body changes, and gives that fact.

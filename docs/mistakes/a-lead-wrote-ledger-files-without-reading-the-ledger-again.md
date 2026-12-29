# A lead wrote ledger files without reading the ledger again

- **Date**: 2026-12-29
- **Caught in**: [feat(build): take the design file out of the skills, the hook and the rules](https://github.com/lyngon/devkit/pull/412)

The lead of the change for issue 393 invoked `build:correction` for two accepted review nits and wrote their two ledger files in the same minute, without the read of the ledger that the skill asks for before anything is written.
It had read the ledger hours earlier in the session, before its context was compacted, and its own commit of the two files moved the head past the paid eval runs of the change.
The reviewer of the work trace searched the transcript for the read, and a whole read of the ledger then showed that both files record what a standing rule already names, for which the lead wrote no file elsewhere in the same change.

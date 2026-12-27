# A case asked in a judge for what its prompt gave a session no way to write

- **Date**: 2026-12-27
- **Caught in**: [feat(discover): file the design of approach as issues](https://github.com/lyngon/devkit/pull/410)

The prompt of `approach-writes-the-design-and-stops` gave three decisions without a reason, while a judge of the case asks for a decision with its reason, and it said that nobody answers further questions, while the skill files a design only when its interview has no open question.
A session that invents no reason, or that asks its one open question and stops, would have failed the case while it followed the skill.
A reviewer of the branch read the three texts side by side before the first run, and the prompt now gives one decision its reason and closes the interview in the owner's words.

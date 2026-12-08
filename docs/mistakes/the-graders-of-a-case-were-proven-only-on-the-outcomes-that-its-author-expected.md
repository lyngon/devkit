# The graders of a case were proven only on the outcomes that its author expected

- **Date**: 2026-12-08
- **Caught in**: [fix(build): correct a kept comment that the comment audit showed to be false](https://github.com/lyngon/devkit/pull/318)

The agent held the four file graders of `clean-comments-corrects-a-kept-comment-that-says-something-false` to eight outcomes of the seeded file, each a way to miss the correction, and none a correct fix that also broke the rule.
The reviewer's script added five such outcomes, a rewritten summary line and a comment after code among them, and all four graders passed each of the five.
Two more graders and two tighter patterns fail all five.

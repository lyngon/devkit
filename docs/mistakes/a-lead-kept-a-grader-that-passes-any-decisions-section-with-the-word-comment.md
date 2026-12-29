# A lead kept a grader that passes any Decisions section with the word comment

- **Date**: 2026-12-29
- **Caught in**: [feat(build): take the design file out of the skills, the hook and the rules](https://github.com/lyngon/devkit/pull/412)

The grader `decisions-points-at-the-comments` of the new case of `build:pull-request` passed a Decisions section that holds the letters "comment" anywhere, and its delegate reported that.
The lead of the change for issue 393 kept it because the grader on Verified reads one word the same way, though the same hand-over runs the comment audit, whose name holds the word.
Two reviewers of the branch named it, and the grader now also asks for the sketch or the phase list in the section.

# A gate sentence forbade every file outside tmp where it meant the working tree

- **Date**: 2026-12-29
- **Caught in**: [feat(build): take the design file out of the skills, the hook and the rules](https://github.com/lyngon/devkit/pull/412)

To bring the gate of `build:figure-it-out` in step with its grader on created files, the lead of the change for issue 393 briefed the clause "create no file outside `tmp/`", and left the gate of `build:architect` without the clause, though its case holds the same grader.
Read to the letter, the clause forbids the ref of the branch that the skill asks for and a file in the system's temporary directory.
The delegate of an earlier fix round and a reviewer of the branch named both, and both gates now say "in the working tree outside `tmp/`".

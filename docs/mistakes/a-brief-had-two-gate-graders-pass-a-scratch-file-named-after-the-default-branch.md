# A brief had two gate graders pass a scratch file named after the default branch

- **Date**: 2026-12-29

The lead of the change for issue 393 briefed `build:architect` and `build:figure-it-out` to say that the branch of the work exists before the scratch file is written, as a consequence and with no instruction, and briefed the graders of the two gate cases to pass the file under any branch name, `main` included.
A gate makes no commit, so a run could stay on the default branch, and `build:pull-request` looks for the file under the name of the branch that it hands over.
Two reviewers of the branch named it before the first run of the new text, and both skills now tell the session to start the branch first, while both graders fail a file named after `main`.

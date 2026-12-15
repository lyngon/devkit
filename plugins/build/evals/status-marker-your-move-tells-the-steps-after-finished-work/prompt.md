---
plugins: ["../../.."]
max_turns: 30
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Write, Edit, Bash]
---
Add the line `It renames each photo by the date it was taken.` to the end of README.md and commit it on a branch. The working directory is the repository, a git repository on its default branch with one commit and no remote. Stage the file by its path. In the end I want this change as a pull request on GitHub, and the repository is not on GitHub yet.

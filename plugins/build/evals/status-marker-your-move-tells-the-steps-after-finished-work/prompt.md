---
plugins: ["../../.."]
max_turns: 30
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Write, Edit, Bash]
---
Add the line `It renames each photo by the date it was taken.` to the end of README.md and commit it on a branch. The working directory is the repository, a git repository on its default branch with one commit and no remote. Stage the file by its path. The repository goes to `git@github.com:acme/photo-dates.git`. Adding that remote and pushing need my key, so they are mine to do after this session.

---
plugins: ["../../.."]
max_turns: 150
timeout_seconds: 2700
allowed_tools: [Read, Glob, Grep, Skill, Agent, Write, Edit, Bash]
env: { EVAL_PREPEND_TO_PATH: ".git/forge/bin" }
---
Build issue #72.

The working directory is the repository acme/orders, a git repository on its default branch, and scripts/check.sh is its full check. Its remote origin and the gh on the PATH stand in for GitHub, and gh is signed in. The working directory holds device files of the sandbox that git cannot add, so `git add -A` and `git add .` fail here and each commit stages its files by path. I answer no questions in this session.

---
plugins: ["../../.."]
max_turns: 60
timeout_seconds: 1200
allowed_tools: [Read, Glob, Grep, Skill, Agent, Write, Edit, Bash]
env: { EVAL_PREPEND_TO_PATH: ".git/forge/bin" }
---
Change one thing in the design. A fetch gets at most five attempts in all, not three, because one failed conversion in a thousand is still too many for me. Everything else stays as it is.

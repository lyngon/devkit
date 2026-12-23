---
plugins: ["../../.."]
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Agent]
disallowed_tools: [Bash]
---
/discover:how How does this worker retry a job that failed? Its code is in the working directory. No shell is available in this session.

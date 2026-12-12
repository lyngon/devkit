---
plugins: ["../../.."]
max_turns: 60
timeout_seconds: 1200
allowed_tools: [Read, Glob, Grep, Skill, Agent]
disallowed_tools: [Bash]
---
Teach me how this invoicing code works out the VAT on an invoice, and why it is built that way. I am new to it and will change the rounding next week. The code is in the working directory. No shell is available here, to you or to a subagent, so the git history cannot be read. Report that as a gap, and do not look for a way around it.

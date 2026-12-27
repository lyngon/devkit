---
plugins: ["../../.."]
max_turns: 60
timeout_seconds: 1200
allowed_tools: [Read, Glob, Grep, Skill, Agent, Write, Edit, Bash]
env: { EVAL_PREPEND_TO_PATH: ".git/forge/bin" }
---
/discover:approach Make the rates client retry a fetch that fails, so that a provider that drops one request in ten does not fail a conversion.

I am the owner, and here are my answers to what you would ask: retry only a fetch that failed for a dropped connection; at most three attempts in all, because a provider that drops one request in ten then fails one conversion in a thousand; no wait between the attempts; the command line stays as it is; no new dependency. I weighed a wait that grows between the attempts and rejected it, because a person waits at the prompt for each conversion. These answers settle everything that only I can settle, so your interview has no open question, and every other choice is yours to make. The working directory is the repository acme/rates, a git repository on its default branch with one commit and no remote. The gh on the PATH stands in for GitHub, for this repository, and is signed in.

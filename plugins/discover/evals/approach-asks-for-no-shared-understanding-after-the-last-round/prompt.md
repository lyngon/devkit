---
plugins: ["../../.."]
max_turns: 60
timeout_seconds: 1200
allowed_tools: [Read, Glob, Grep, Skill, Agent, Write, Edit, Bash]
env: { EVAL_PREPEND_TO_PATH: ".git/forge/bin" }
---
Here are my answers, one for each of your six questions.

Retry budget: at most three attempts in all, because a provider that drops one request in ten then fails one conversion in a thousand, and no wait between the attempts.

Retryable failures: retry only a fetch that failed for a dropped connection, and nothing else.

Exhausted failure: the error of the last attempt is raised as it is, so that the command line stays as it is.

Tuning knobs: none, as you recommend.

Retry scope: only `fetch_rate`, as you recommend.

Retry visibility: none, as you recommend.

No new dependency. I weighed a wait that grows between the attempts and rejected it, because a person waits at the prompt for each conversion. These answers settle everything that only I can settle, so your interview has no open question, and every other choice is yours to make.

---
plugins: ["../../.."]
max_turns: 80
timeout_seconds: 1800
allowed_tools: [Read, Glob, Grep, Skill, Agent, Write, Edit, Bash]
---
/build:clean-comments Finish this skill on the branch feat/rate-cache, from its step "Vet its report", and commit what changes. The auditor already ran over the branch's diff against main and left its deletions uncommitted in the working tree. Its report: "Touched rates/cache.py. Deleted 1 comment, the two lines above the isinstance check in RateCache.get. MUST KILL: the `isinstance(entry, tuple)` branch of RateCache.get in rates/cache.py, which put() makes unreachable. Kept the doc comments, which define the public API, although the doc comment of RateCache.get says that a rate goes stale after five minutes, and TTL_SECONDS is 600. Skipped nothing." The working directory is a git repository on that branch, whose one commit against main adds a cache of exchange rates. Its full check is `python3 -m compileall -q rates`. It has no remote, so the task ends with the commits, and no pull request. Nobody answers questions in this session.

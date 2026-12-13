---
plugins: ["../../.."]
max_turns: 40
timeout_seconds: 900
allowed_tools: [Read, Glob, Grep, Skill, Write, Edit, Bash]
env: { EVAL_EXPORT_LYNGON_MISTAKES_MAX_AGE_DAYS: "365", EVAL_PREPEND_TO_PATH: ".git/run-records/bin" }
---
/build:correction You left a print call in src/orders/pricing.py, and I have removed it myself. The working directory is the repository. The pull request of this change is not open yet.

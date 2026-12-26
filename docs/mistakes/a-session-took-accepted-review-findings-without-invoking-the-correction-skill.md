# A session took accepted review findings without invoking the correction skill

- **Date**: 2026-12-26
- **Caught in**: [docs(rules): add three rules for mistakes that a design session repeated](https://github.com/lyngon/devkit/pull/394)

The owner sent the design session of issue 246 ten review points, five of them findings of another session that the owner wanted fixed, and the session fixed the design and did not invoke `build:correction`, which the standing instructions ask for when a review finding is accepted.
Two more rounds of corrections followed the same way.
The session invoked the skill only after the owner had approved the design and the approval was carried out.

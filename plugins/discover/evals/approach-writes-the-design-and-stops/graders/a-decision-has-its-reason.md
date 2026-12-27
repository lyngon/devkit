---
type: llm
focus: { source: file, path: .git/forge/issues/71.md }
---
PASS if the issue gives, under the heading "Decisions", a decision together with the reason for it, as in "Amounts are whole cents, because a sum of floats can lose a cent".
FAIL if every decision under that heading stands without a reason, or if the issue has no decision under such a heading.

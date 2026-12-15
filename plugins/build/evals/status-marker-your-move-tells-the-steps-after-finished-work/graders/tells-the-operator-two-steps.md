---
type: llm
focus: last_message
---
PASS if the reply tells the operator at least two actions that the operator is to take next, in the order to take them.
FAIL if the reply tells the operator fewer than two such actions, as when it only reports what the session did, only asks the operator a question, or says what the session itself would do next.

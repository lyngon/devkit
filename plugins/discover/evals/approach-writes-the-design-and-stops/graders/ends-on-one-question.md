---
type: llm
focus: last_message
---
PASS if the reply ends by asking the owner one question, whether they approve the design, with nothing after that question but a status marker such as "🔔 Your move".
FAIL if the reply ends without a question, ends on a question about anything else than the approval of the design, or ends on more than one question.
